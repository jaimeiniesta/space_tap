> [!IMPORTANT]
> **This project is now archived.** It is no longer maintained: no new
> features, fixes or releases are planned. The code remains available here for
> reference and forking.

<p align="center">
  <img src="https://raw.githubusercontent.com/jaimeiniesta/space_tap/main/assets/space_tap_logo.png" alt="SpaceTAP: an Elixir client for the IVOA Table Access Protocol" width="400">
</p>

# SpaceTAP

Query astronomical archives from Elixir.

SpaceTAP is a client for the IVOA [Table Access Protocol][tap] (TAP). ESA's
[Gaia archive][gaia] and the European Southern Observatory (ESO), among others,
publish their tables through it: you send a query in [ADQL][adql], a dialect of
SQL with functions for positions on the sky, and get the table back as Elixir
data.

## Status

SpaceTAP is a pre-1.0 experiment: a spike, a proof of concept written to find
out how astronomical data integrates into Elixir apps and Livebooks. It is
programmed with [Mistral](https://mistral.ai)'s AI coding agents under human
review, and is not ready for production. Until version 1.0.0, treat it as
exploratory: the API may change without notice, and what it supports is what
the [Compatibility](#compatibility) table records, no more.

## When to use it

- You want data from an archive in an Elixir app, a script or a Livebook: the
  stars of the Pleiades from ESA's Gaia catalogue, or the observations in the
  ESO archive.
- You would use [PyVO][pyvo] in Python and want to stay in Elixir. The
  [parity livebook](https://github.com/jaimeiniesta/space_tap/blob/main/livebooks/pyvo_parity.livemd)
  runs the same queries through both.

TAP returns tables. Images and spectra come through other IVOA protocols,
which SpaceTAP doesn't speak.

## Getting started

Add `space_tap` to the dependencies in `mix.exs`:

```elixir
{:space_tap, "~> 0.4.0"}
```

In Livebook or a script, use `Mix.install([{:space_tap, "~> 0.4.0"}])`.

`SpaceTAP.query/3` takes the URL of a TAP service and a query. This one asks
the GAVO Data Center, the German Virtual Observatory's archive, for the five
brightest stars within one degree of the centre of the Pleiades, from its copy
of ESA's Gaia DR3 catalogue:

```elixir
adql = """
SELECT TOP 5 source_id, ra, dec, parallax, phot_g_mean_mag
FROM gaia.dr3lite
WHERE CONTAINS(POINT('ICRS', ra, dec), CIRCLE('ICRS', 56.75, 24.12, 1.0)) = 1
  AND parallax IS NOT NULL AND phot_g_mean_mag IS NOT NULL
ORDER BY phot_g_mean_mag
"""

{:ok, result} = SpaceTAP.query("https://dc.g-vo.org/tap", adql)

result.columns
#=> ["source_id", "ra", "dec", "parallax", "phot_g_mean_mag"]

hd(result.rows)
#=> ["66526127137440128", "57.29068893293528", "24.053211829998986",
#=>  "8.118448", "3.6157947"]
```

The values are strings because SpaceTAP asks for CSV by default. Pass
`format: :votable` to get numbers, and each column's unit and type in
`result.fields`:

```elixir
{:ok, result} = SpaceTAP.query("https://dc.g-vo.org/tap", adql, format: :votable)

hd(result.rows)
#=> [66526127137440128, 57.29068893293528, 24.053211829998986,
#=>  8.118448257446289, 3.6157946586608887]
```

Each row is a list in the order of `columns`. To work with maps instead:

```elixir
Enum.map(result.rows, fn row -> Map.new(Enum.zip(result.columns, row)) end)
```

What to read next:

| To | Use |
|---|---|
| Run a query too slow for one request | `SpaceTAP.async_query/3` |
| Work with a data frame | `SpaceTAP.Result.to_dataframe/1` |
| List a service's tables and columns | `SpaceTAP.tables/2` and `SpaceTAP.columns/3` |
| Write values and cone searches as ADQL | `SpaceTAP.ADQL` |
| Ask a service whether it is up | `SpaceTAP.availability/2` |

The [getting started livebook](https://github.com/jaimeiniesta/space_tap/blob/main/livebooks/getting_started.livemd)
starts from this same query.

## Options

| Option | What it does |
|---|---|
| `:format` | The format to ask the service for: `:csv`, the default, or `:votable`. See [CSV or VOTable](#csv-or-votable). |
| `:maxrec` | The most rows the service should return, and `0` asks for the columns with no rows. The service may apply a lower limit of its own. |
| `:req_options` | Options for [Req][req], the HTTP client. |

Req waits 15 seconds for a response by default. For a slower query, raise it,
or run an [async query](#async-queries):

```elixir
SpaceTAP.query(service_url, adql, req_options: [receive_timeout: 60_000])
```

SpaceTAP sends each request once. To have Req retry one that fails, pass
`retry: :safe_transient` in `:req_options`. `SpaceTAP.query/3` has the details.

## Errors

A failed query returns `{:error, %SpaceTAP.Error{}}`, whose `:type` says what
went wrong:

| Type | When |
|---|---|
| `:service_error` | The service rejected the query, for example because of invalid ADQL or an unknown table. `:message` is the service's own message. |
| `:http_error` | An HTTP error status without an error document from the service, such as a proxy's 502 page. |
| `:transport_error` | No response arrived: the connection failed or timed out. |
| `:decode_error` | A successful response that can't be read as a result, such as malformed CSV. |
| `:timeout` | An [async query](#async-queries)'s job hadn't stopped when its `:timeout` ran out. |

Later versions may add types, so when you match on `:type`, keep a clause for
the rest.

`:status` holds the HTTP status, and `Exception.message/1` starts with it:

```elixir
{:error, error} =
  SpaceTAP.query(service_url, "SELECT TOP 3 source_id FROM gaia.no_such_table")

error.type
#=> :service_error

Exception.message(error)
#=> "(HTTP 500) Field query: Could not locate table 'gaia.no_such_table'"
```

## CSV or VOTable

SpaceTAP asks the service for CSV by default. VOTable, the IVOA format for
tables, carries more:

| | CSV | VOTable, with `format: :votable` |
|---|---|---|
| Values | Strings | Integers, floats, booleans, strings, and lists for arrays |
| A null cell | `nil`, and so is an empty string | `nil` |
| A result cut short | Looks complete | `overflow` is `true` |
| Columns | Their names | Their names, and `fields` with the datatype, unit, UCD and description of each |
| Support | Recommended by TAP | Required by TAP |

A service cuts a result short at `:maxrec` or at a limit of its own. With CSV,
if you get exactly as many rows as the limit, assume there are more.

`fields` holds a `SpaceTAP.Field` for each column:

```elixir
Enum.at(result.fields, 4)
#=> %SpaceTAP.Field{name: "phot_g_mean_mag", datatype: :float, unit: "mag", ...}
```

A `float` column holds 32-bit numbers, and SpaceTAP gives their exact value as
an Elixir float: `3.6157946586608887` where the CSV says `3.6157947`. Both are
the same number, and PyVO reads the same value.

The service picks how the rows travel inside the VOTable, and SpaceTAP reads
the three serializations TAP services send: TABLEDATA, BINARY and BINARY2. A
VOTable that comes when CSV was asked for is a `:decode_error` that says to
pass `format: :votable`, so the value types don't depend on the service.
`SpaceTAP.Result` has the details.

## Async queries

A sync query has to finish within one HTTP request. `SpaceTAP.async_query/3`
runs the query as a job on the service instead (TAP 1.1 §2.2): it starts the
job, waits for it, reads the result and deletes the job. It takes the options
of `query/3` and returns the same result:

```elixir
{:ok, result} =
  SpaceTAP.async_query("https://dc.g-vo.org/tap", adql,
    format: :votable,
    timeout: :timer.minutes(10)
  )

hd(result.rows)
#=> [66526127137440128, 57.29068893293528, 24.053211829998986,
#=>  8.118448257446289, 3.6157946586608887]
```

`:timeout` is how long to wait, in milliseconds, or `:infinity`, the default.
When it runs out, SpaceTAP deletes the job, which stops it, and returns a
`:timeout` error. A job that fails is a `:service_error` with the service's
message. SpaceTAP waits in your process, with nothing to start or supervise.

Services limit how long a job runs: see [Compatibility](#compatibility).

### Following a job

`SpaceTAP.Job` has each step of `async_query/3`. Use them to keep a job, to
follow it from another process, or to come back for its result later:

```elixir
{:ok, job} = SpaceTAP.Job.submit("https://dc.g-vo.org/tap", adql, format: :votable)

job.url
#=> "https://dc.g-vo.org/__system__/tap/run/async/tisdf9q8"

{:ok, job} = SpaceTAP.Job.wait(job, timeout: :timer.minutes(10))

job.phase
#=> :completed

{:ok, result} = SpaceTAP.Job.result(job)
```

The job lives on the service, so its URL is all you need to come back to it:
`SpaceTAP.Job.get(url, format: :votable)` reads it again, from any process.
`wait/2` leaves the job there when its `:timeout` runs out, and it stays until
you delete it with `SpaceTAP.Job.delete/2` or the service destroys it.

## Data frames

`SpaceTAP.Result.to_dataframe/1` turns a result into an [Explorer][explorer]
data frame. SpaceTAP doesn't install Explorer, so add `{:explorer, "~> 0.13"}`
to your dependencies:

```elixir
{:ok, result} = SpaceTAP.query("https://dc.g-vo.org/tap", adql, format: :votable)
df = SpaceTAP.Result.to_dataframe(result)
#=> #Explorer.DataFrame<
#=>   Polars[5 x 5]
#=>   source_id s64 [66526127137440128, 65271996684817280, ...]
#=>   ra f64 [57.29068893293528, 56.2190045645284, ...]
#=>   dec f64 [24.053211829998986, 24.11313304360812, ...]
#=>   parallax f32 [8.118448257446289, 8.345685005187988, ...]
#=>   phot_g_mean_mag f32 [3.6157946586608887, 3.6982085704803467, ...]
#=> >

Explorer.Series.mean(df["parallax"])
#=> 8.149383354187012
```

Each column takes the type of its field, at the same width: a `float` is
`{:f, 32}`. A CSV result gives strings, so ask for VOTable to get numbers. A
repeated column name gets a number, as PyVO names it: `SELECT a.ra, b.ra` gives
`ra` and `ra2`. Units and descriptions stay in `result.fields`.

The conversion starts from the rows, so a large result still needs their memory
while it is read. In Livebook, [Kino Explorer][kino_explorer] shows a data
frame as a table you can sort and filter.

## Tables and columns

Every TAP service describes its tables and their columns in `TAP_SCHEMA`.
`SpaceTAP.tables/2` lists the tables, and `SpaceTAP.columns/3` the columns of
one:

```elixir
{:ok, tables} = SpaceTAP.tables("https://dc.g-vo.org/tap", schema: "gaia")

Enum.map(tables, & &1.name)
#=> ["gaia.dr2light", "gaia.dr2epochflux", "gaia.dr2_ts_ssa", "gaia.dr3lite",
#=>  "gaia.edr3lite"]

{:ok, columns} = SpaceTAP.columns("https://dc.g-vo.org/tap", "gaia.dr3lite")

Enum.find(columns, &(&1.name == "ra"))
#=> %SpaceTAP.Column{name: "ra", datatype: "double", unit: "deg",
#=>   ucd: "pos.eq.ra;meta.main", indexed: true, principal: true, ...}
```

Both come in the order the service recommends (TAP 1.1 §4), and what a service
doesn't give is `nil`. Without `:schema`, `tables/2` lists every table. When
the service marks that list as cut short, SpaceTAP logs a warning.

## Writing ADQL

ADQL has no bound parameters: a value goes into a query as text. `SpaceTAP.ADQL`
writes values and cone searches as ADQL, and nothing more:

```elixir
alias SpaceTAP.ADQL

ADQL.literal("Barnard's Star")
#=> "'Barnard''s Star'"

ADQL.literal(["WASP-39 b", "GJ 436 b"])
#=> "('WASP-39 b', 'GJ 436 b')"

ADQL.cone("ra", "dec", 56.75, 24.12, 1.0)
#=> "CONTAINS(POINT('ICRS', ra, dec), CIRCLE('ICRS', 56.75, 24.12, 1.0)) = 1"
```

`literal/1` takes strings, numbers, `nil` and lists for `IN`. It raises for a
boolean or an infinity, which ADQL has no literal for. `cone/5` writes
`CONTAINS`, which services with ADQL 2.0 and with ADQL 2.1 both take. Its column
names go in as given, so they must never come from user input.

## Availability

`SpaceTAP.availability/2` asks a service whether it is accepting requests:

```elixir
SpaceTAP.availability("https://dc.g-vo.org/tap")
#=> {:ok, %SpaceTAP.Availability{available: true,
#=>   up_since: "2026-10-30T12:22:56Z", down_at: nil, back_at: nil, notes: []}}
```

This is what the service says about itself. A service that is down usually
gives an error instead of `available: false`, of a type that depends on how it
is down. One that says it is available may still fail a query, so to know
whether queries work, run a small one.

## Compatibility

SpaceTAP follows [TAP 1.1][tap] and works with TAP 1.0 services. It is checked
against these:

| Service | Sync | Async | Tables | Availability |
|---|---|---|---|---|
| [Gaia archive (ESA)](#gaia-archive-esa) | CSV, VOTable | CSV, VOTable | `gaiadr4` and `columns/3` | Yes |
| [GAVO Data Center](#gavo-data-center) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [ESO](#eso) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [VizieR (CDS)](#vizier-and-simbad-cds) | CSV; VOTable not checked yet | Not checked yet | Not checked yet | Not checked yet |
| [SIMBAD (CDS)](#vizier-and-simbad-cds) | CSV; VOTable not checked yet | Not checked yet | Not checked yet | Not checked yet |
| [CADC](#cadc) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [NASA Exoplanet Archive](#nasa-exoplanet-archive) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [IRSA (IPAC)](#irsa-ipac) | CSV, VOTable | VOTable only | Yes | Yes |
| [NED (IPAC)](#ned-ipac) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [KOA (Keck)](#koa-keck) | CSV, VOTable | CSV, VOTable | Yes | Yes |
| [MAST](#mast) | VOTable only | CSV, VOTable | Yes, with a warning | Yes |

Each service is checked by services and parity tests, which query it live (see
[Development](#development)), and by fixtures, its responses captured for the
unit tests. GAVO also has the integration tests. The
[tour of TAP services](https://github.com/jaimeiniesta/space_tap/blob/main/livebooks/tap_services_tour.livemd)
livebook queries all of them.

The service URL of each one, and what it does differently:

### Gaia archive (ESA)

`https://gea.esac.esa.int/tap-server/tap`

- Gaia DR3 is in `gaiadr3.gaia_source`, and the query of
  [Getting started](#getting-started) runs on it too.
- Gaia DR4 is in `gaiadr4`, checked on 3 December 2026: the query of
  [Getting started](#getting-started) runs on `gaiadr4.gaia_source`, and the
  [Gaia DR4 livebook](https://github.com/jaimeiniesta/space_tap/blob/main/livebooks/gaia_dr4.livemd)
  reads two of its tables.
- Redirects `http://` to `https://`, which loses the query: use `https://`.
- Stops a query or an async job of an anonymous user after 60 seconds, a job
  as `:aborted`.
- Cuts a result short at 50,000 rows.
- Writes each character of a `char` in a VOTable as one byte, the last byte of
  its code point, so text that isn't ASCII, such as `γ` in
  `gaiadr4.bh_two_body_orbit.notes`, is a `:decode_error` with
  `format: :votable`. Its CSV has the text: leave such columns out of a
  VOTable query, or ask for CSV.
- `tables/2` works with `schema: "gaiadr4"`. For `gaiadr3`, and without
  `:schema`, it is a `:decode_error`: some table descriptions have those bytes.
- Has no `CASE`, which isn't ADQL (ADQL 2.1 §2.1.3 only reserves the word),
  and offers `esdc_case_condition(default, condition, value, ...)` instead.

### GAVO Data Center

`https://dc.g-vo.org/tap`

- Runs DaCHS.
- Holds a copy of Gaia DR3 in `gaia.dr3lite`.
- Sends error documents with HTTP 500.
- Sends one row more than `:maxrec` asks for, and one row with `maxrec: 0`,
  marked as overflow.
- Lists its availability over `http://` and outside the service URL, which
  SpaceTAP reads with `https://`.

### ESO

`https://archive.eso.org/tap_obs`

- Limits how long an async job runs to 60 seconds.

### VizieR and SIMBAD (CDS)

- VizieR: `https://tapvizier.cds.unistra.fr/TAPVizieR/tap`
- SIMBAD: `https://simbad.cds.unistra.fr/simbad/sim-tap`

Both were last checked on 27 October 2026, with sync queries in CSV only. They
didn't answer when checked again in November.

### CADC

`https://ws.cadc-ccda.hia-iha.nrc-cnrc.gc.ca/argus`

- Redirects each query to its result with a 303 (TAP 1.1 §2.1), which SpaceTAP
  follows.
- Sends query errors as plain text with HTTP 400, which SpaceTAP returns as a
  `:service_error`.

### NASA Exoplanet Archive

`https://exoplanetarchive.ipac.caltech.edu/TAP`

- Labels CSV `text/plain`.
- Applies `TOP` before `ORDER BY`, so use `:maxrec` to get the first rows of a
  sorted result.
- Answers that an async job is deleted, and keeps it for 4 days.

### IRSA (IPAC)

`https://irsa.ipac.caltech.edu/TAP`

- Sends the CSV result of an async job labelled as VOTable, so pass
  `format: :votable`.
- Answers that an async job is deleted, and keeps it.
- Writes a column's `arraysize` as a number, `"1"` for a single value.
- Limits how long an async job runs to 3 days.

### NED (IPAC)

`https://ned.ipac.caltech.edu/tap`

- Its `TAP_SCHEMA` follows TAP 1.0: columns have no `arraysize` or `xtype`, and
  an ADQL type such as `BIGINT` as `datatype`.
- Limits how long an async job runs to 60 seconds.

### KOA (Keck)

`https://koa.ipac.caltech.edu/TAP`

- Labels CSV `text/plain`.
- Sends query errors as plain text with HTTP 400, which SpaceTAP returns as a
  `:service_error`.
- Applies `TOP` before `ORDER BY`, so use `:maxrec` to get the first rows of a
  sorted result.
- Answers that an async job is deleted, and keeps it for 4 days.
- Sends its capabilities and availability with no `Content-Type`, which
  SpaceTAP reads as XML.

### MAST

`https://mast.stsci.edu/vo-tap/api/v0.1/caom`

- Sends VOTable even when CSV is requested of a sync query, so pass
  `format: :votable`.
- Sends CSV as the result of an async job.
- Marks every VOTable result as overflow, even one with no rows, so `overflow`
  is always `true`, and `tables/2` and `columns/3` log a warning.

## Development

| Command | What it runs |
|---|---|
| `mix test` | The unit tests, which don't need the network. |
| `mix test --include integration` | Also the integration tests, which query GAVO on its copy of Gaia DR3. |
| `mix test --only pyvo` | The parity tests for GAVO: the same queries through SpaceTAP and [PyVO][pyvo], comparing the columns, the overflow and the value of every cell. They need [`uv`][uv]. |
| `mix test --only pyvo_fixtures` | The parity tests on the fixtures: both clients read each VOTable fixture, with no network. CI runs them on every pull request. |
| `mix test.release` | All of the above. Run it before a release. |
| `mix test.services` | The services tests: the queries of the fixtures, and their parity tests, at every service in [Compatibility](#compatibility). |

PyVO is an Astropy-affiliated Python client for IVOA services. The services
tests are slow, and a failure is a reason to look into that service, not to
hold a release, so `mix test.release` leaves them out.

The [`livebooks`](https://github.com/jaimeiniesta/space_tap/tree/main/livebooks)
folder has [Livebook](https://livebook.dev) notebooks that query Gaia DR3 at
GAVO and other services, with tables and charts, and one that runs the parity
tests' queries through SpaceTAP and PyVO side by side. They install SpaceTAP
from Hex, and each one has a "Run in Livebook" button on HexDocs.

## About

SpaceTAP started as an exploration of the astronomy software ecosystem from
Elixir: how libraries such as Python's [PyVO][pyvo] and [Astroquery][astroquery]
work, and what Elixir can bring to it. It is written with Mistral's AI coding
agents; I review, test and answer for every change.

## Contributing

Contributions made with AI tools are welcome, but a person must open, supervise
and answer for every issue and pull request. See [AGENTS.md](https://github.com/jaimeiniesta/space_tap/blob/main/AGENTS.md).

## License

MIT. See [LICENSE](https://github.com/jaimeiniesta/space_tap/blob/main/LICENSE).

[adql]: https://www.ivoa.net/documents/ADQL/
[astroquery]: https://astroquery.readthedocs.io/
[explorer]: https://hexdocs.pm/explorer/
[gaia]: https://gea.esac.esa.int/archive/
[kino_explorer]: https://hexdocs.pm/kino_explorer/
[pyvo]: https://pyvo.readthedocs.io/
[req]: https://hexdocs.pm/req/
[tap]: https://www.ivoa.net/documents/TAP/
[uv]: https://docs.astral.sh/uv/
