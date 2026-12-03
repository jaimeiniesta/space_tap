# Gaia fixtures

Keep these files byte for byte as Gaia sent them: don't reformat or edit them.
A pretty-printer would, for example, add the XML declaration that Gaia's error
documents lack. To read one indented, run `xmllint --format <file>`; to change
one, capture it again.

Responses from the Gaia archive sync endpoint, captured on 2026-10-22 with:

```bash
curl -sS -o <file> https://gea.esac.esa.int/tap-server/tap/sync \
  --data-urlencode "REQUEST=doQuery" --data-urlencode "LANG=ADQL" \
  --data-urlencode "FORMAT=csv" --data-urlencode "QUERY=<query>"
```

| File | Extra parameters | Query |
|---|---|---|
| `pleiades.csv` | | `SELECT TOP 5 source_id, designation, ra, dec, parallax, phot_g_mean_mag FROM gaiadr3.gaia_source WHERE CONTAINS(POINT('ICRS', ra, dec), CIRCLE('ICRS', 56.75, 24.12, 1.0)) = 1 AND parallax IS NOT NULL AND phot_g_mean_mag IS NOT NULL ORDER BY phot_g_mean_mag` |
| `nulls.csv` | | `SELECT TOP 3 source_id, designation, ra, dec, parallax FROM gaiadr3.gaia_source WHERE parallax IS NULL` |
| `maxrec_0.csv` | `MAXREC=0` | `SELECT TOP 3 source_id, ra, dec FROM gaiadr3.gaia_source` |
| `nulls_single_column.csv` | | `SELECT TOP 3 parallax FROM gaiadr3.gaia_source WHERE parallax IS NULL` |

All came back with HTTP 200, `Content-Type: text/csv` and LF line endings.
`nulls_single_column.csv` was captured on 2026-10-27: each NULL row is an empty
line after the header.

The VOTable documents were captured on 2026-10-23 with the same request:

| File | Extra parameters | Query | HTTP | Content-Type |
|---|---|---|---|---|
| `ok.xml` | `FORMAT=votable` (instead of `csv`) | `SELECT TOP 3 source_id FROM gaiadr3.gaia_source` | 200 | `application/x-votable+xml` |
| `syntax_error.xml` | | `SELEC TOP 3 source_id FROM gaiadr3.gaia_source` | 400 | `application/xml;charset=UTF-8` |
| `unknown_table.xml` | | `SELECT TOP 3 source_id FROM gaiadr3.no_such_table` | 400 | `application/xml;charset=UTF-8` |
| `overflow.xml` | `FORMAT=votable` (instead of `csv`), `MAXREC=3` | `SELECT TOP 10 source_id FROM gaiadr3.gaia_source` | 200 | `application/x-votable+xml` |

The error documents are VOTable 1.2 with no XML declaration, and Gaia sends them
although CSV was requested. `ok.xml` has a single `QUERY_STATUS` of `OK` before
the table; `overflow.xml` is the same document with a second one, `OVERFLOW`,
after it. Both carry their table data as BINARY2.

`sync_get.xml` is Gaia's answer to a `GET /sync` with no parameters, which is
what a client sends after Gaia redirects `http://` to `https://` with a 302 and
the POST becomes a GET. It came back with HTTP 200 and
`Content-Type: text/xml;charset=UTF-8`: an empty list of async jobs, which isn't
a result. Captured on 2026-10-27 with:

```bash
curl -sS -o sync_get.xml https://gea.esac.esa.int/tap-server/tap/sync
```

The VOTable result was captured on 2026-11-10 with the same request and `FORMAT=votable` instead of `csv`:

| File | Query | HTTP | Content-Type |
|---|---|---|---|
| `pleiades.xml` | `SELECT TOP 5 source_id, designation, ra, dec, parallax, phot_g_mean_mag FROM gaiadr3.gaia_source WHERE CONTAINS(POINT('ICRS', ra, dec), CIRCLE('ICRS', 56.75, 24.12, 1.0)) = 1 AND parallax IS NOT NULL AND phot_g_mean_mag IS NOT NULL ORDER BY phot_g_mean_mag` | 200 | `application/x-votable+xml` |

Its rows are BINARY2. Besides the table, its results `RESOURCE` holds `PARAM`s, each with a `DESCRIPTION`, and a nested `RESOURCE`, and a `RESOURCE` of type `meta` with DataLink service descriptors follows it.

A result with two columns of the same name was captured on 2026-11-18 with the same request and `FORMAT=votable` instead of `csv`:

| File | Query | HTTP | Content-Type |
|---|---|---|---|
| `repeated_names.xml` | `SELECT TOP 1 table_name, table_name FROM TAP_SCHEMA.tables` | 200 | `application/x-votable+xml` |

Gaia names both `FIELD`s `table_name`, with no `ID`. Its rows are BINARY2.

## Job documents

The files in `jobs/` are job documents: what the Gaia archive returned for the URL
of an async job (TAP 1.1 §2.2, UWS 1.1 §2.2.1.1). They were captured on
2026-11-16 with:

```bash
curl -sS -D - -o /dev/null https://gea.esac.esa.int/tap-server/tap/async \
  --data-urlencode "REQUEST=doQuery" --data-urlencode "LANG=ADQL" \
  --data-urlencode "FORMAT=votable" --data-urlencode "PHASE=RUN" \
  --data-urlencode "QUERY=<query>"
curl -sS -o <file> <job URL>
```

The first request answers HTTP 303, with the URL of the job in `Location`, and
the second, repeated until the job ended, reads the job with HTTP 200.

| File | Query | Phase | Content-Type |
|---|---|---|---|
| `jobs/completed.xml` | `SELECT TOP 5 source_id, designation, ra, dec, parallax, phot_g_mean_mag FROM gaiadr3.gaia_source WHERE CONTAINS(POINT('ICRS', ra, dec), CIRCLE('ICRS', 56.75, 24.12, 1.0)) = 1 AND parallax IS NOT NULL AND phot_g_mean_mag IS NOT NULL ORDER BY phot_g_mean_mag` | COMPLETED | `text/xml;charset=UTF-8` |
| `jobs/error.xml` | `SELECT TOP 1 nosuchcolumn FROM TAP_SCHEMA.tables` | ERROR | `text/xml;charset=UTF-8` |
| `jobs/executing.xml` | the same as `completed.xml`, at the first GET | EXECUTING | `text/xml;charset=UTF-8` |

`executing.xml` is the job of `completed.xml` while it ran. The documents
say `version="1.0"` and write values in CDATA sections. They also repeat the IP
address and the User-Agent of the client that created the job. The IP address
is the one change made to a captured file: it was replaced with `192.0.2.1`, an
address reserved for documentation (RFC 5737).

## TAP_SCHEMA

`tap_schema_tables.xml` and `tap_schema_columns.xml` are what the Gaia archive answered on 2026-11-19 to the queries `SpaceTAP.tables/2` and `SpaceTAP.columns/3` send, captured with:

```bash
curl -sS -o <file> https://gea.esac.esa.int/tap-server/tap/sync \
  --data-urlencode "REQUEST=doQuery" --data-urlencode "LANG=ADQL" \
  --data-urlencode "FORMAT=votable" --data-urlencode "QUERY=<query>"
```

| File | Query | HTTP | Content-Type |
|---|---|---|---|
| `tap_schema_tables.xml` | `SELECT * FROM TAP_SCHEMA.tables` | 200 | `application/x-votable+xml` |
| `tap_schema_columns.xml` | `SELECT * FROM TAP_SCHEMA.columns WHERE table_name = 'gaiadr3.gaia_source'` | 200 | `application/x-votable+xml` |

Both carry their rows as BINARY2. `tap_schema_tables.xml` lists the tables of every schema: on 19 and 21 November 2026, any `WHERE` on `TAP_SCHEMA.tables`, such as the `WHERE schema_name = 'gaiadr3'` that `tables/2` sends with `schema: "gaiadr3"`, gave HTTP 500 with an error in the SQL Gaia wrote for it: `missing FROM-clause entry for table "cte_authorisation_…"`, with a number that changes from one query to the next. On 3 December 2026 that `WHERE` worked again.

Several table descriptions in `tap_schema_tables.xml` write a no-break space as the byte `0xA0`, its code in Latin-1, as in the description of `gaiadr3.gaia_source_simulation`: `Frame\xa0(Charlot et al.,\xa02020`. That byte is neither ASCII, which VOTable 1.5 §6 requires of a `char`, nor valid UTF-8, so SpaceTAP and astropy both refuse the file, and `tables/2` is a `:decode_error` at Gaia. `columns/3` reads the columns of `gaiadr3.gaia_source`.

## Gaia DR4

Gaia DR4 opened on 2 December 2026, in the schema `gaiadr4`. These files were captured on 3 December 2026 with the request of the first section, `FORMAT=csv` or `FORMAT=votable`:

| File | Query | HTTP | Content-Type |
|---|---|---|---|
| `dr4_black_holes.csv`, `dr4_black_holes.xml` | `SELECT source_id, gaia_black_hole_name, confidence_level, period, m2, tuwe_uncertainty_rescaled, correlations FROM gaiadr4.bh_two_body_orbit WHERE gaia_black_hole_name IN ('Gaia-BH1', 'Gaia-BH2', 'Gaia-BH3', 'Gaia-BH4', 'Gaia-BH5') ORDER BY source_id` | 200 | `text/csv`, `application/x-votable+xml` |
| `dr4_notes.csv`, `dr4_notes.xml` | `SELECT source_id, notes FROM gaiadr4.bh_two_body_orbit WHERE source_id = 5885805285333049856` | 200 | `text/csv`, `application/x-votable+xml` |

`dr4_black_holes` has a `long`, a `char`, a `short`, a `double`, a `float`, a `boolean` that is null in two rows, and a `float[*]` of 66 or 91 values, which the CSV writes as text in parentheses. The VOTable documents carry their rows as BINARY2.

The note of `dr4_notes` is `Classified as Be or γ Cas-type variable by the Gaia variability pipeline.` The CSV has it in UTF-8. The VOTable writes each character of the `char` as one byte, the last byte of its code point, so `γ` (U+03B3) is the byte `0xB3`, which isn't ASCII, as VOTable 1.5 §6 requires: SpaceTAP and astropy both refuse the file. The same happens to the table descriptions of `tap_schema_tables.xml`, where a no-break space (U+00A0) is `0xA0`.

`jobs/aborted.xml` is the job document of an async query that Gaia aborted after the 60 seconds an anonymous user gets, read by `SpaceTAP.Job.wait/2` on 3 December 2026 before `async_query/3` deleted the job. Its query is a join of three DR4 tables, `gaia_exoplanet_candidates`, `nss_two_body_orbit` and `nss_masses`, with two `LEFT JOIN`s. Its IP address was replaced with `192.0.2.1`, like those of the other job documents.

## VOSI

`capabilities.xml` and `availability.xml` are the documents the Gaia archive served on 2026-11-18 for `SpaceTAP.availability/2`, captured with:

```bash
curl -sS -o capabilities.xml https://gea.esac.esa.int/tap-server/tap/capabilities
curl -sS -o availability.xml https://gea.esac.esa.int/tap-server/tap/availability
```

| File | URL | HTTP | Content-Type |
|---|---|---|---|
| `capabilities.xml` | `https://gea.esac.esa.int/tap-server/tap/capabilities` | 200 | `text/xml;charset=UTF-8` |
| `availability.xml` | `https://gea.esac.esa.int/tap-server/tap/availability`, the access URL of the `ivo://ivoa.net/std/VOSI#availability` capability | 200 | `text/xml;charset=UTF-8` |

The access URL has white space around it.
