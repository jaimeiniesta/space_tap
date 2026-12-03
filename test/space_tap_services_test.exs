defmodule SpaceTAPServicesTest do
  # Responses captured from the services in the README's Compatibility table,
  # served with the status and Content-Type each service sent. Each service
  # folder in test/fixtures says how they were captured. The integration and
  # services tests check that the services still answer this way.
  use ExUnit.Case, async: true

  alias SpaceTAP.{Error, Result}

  @fixtures Path.expand("fixtures", __DIR__)

  # {service, fixture, status, Content-Type, columns, {row index, row}}. Each
  # result has 5 rows.
  @csv_results [
    {"GAVO", "gavo/hipparcos.csv", 200, "text/csv;header=present",
     ["hipno", "ra", "dec", "vmag", "parallax", "SpType"],
     {0, ["1", "0.00091185", "1.08901332", "9.1", "9.833333e-07", "F5"]}},
    {"GAVO's Gaia DR3", "gavo/pleiades.csv", 200, "text/csv;header=present",
     ["source_id", "ra", "dec", "parallax", "phot_g_mean_mag"],
     {0,
      ["66526127137440128", "57.29068893293528", "24.053211829998986", "8.118448", "3.6157947"]}},
    {"IRSA", "irsa/columns.csv", 200, "text/csv",
     ["table_name", "column_name", "datatype", "unit", "description"],
     {0, ["fp_psc", "ra", "double", "deg", "right ascension (J2000 decimal deg)"]}},
    {"NED", "ned/objdir.csv", 200, "text/csv;charset=UTF-8",
     ["prefname", "prefphytype", "ra", "dec", "z", "zflag"],
     {0, ["2XMM J034620.0+241343", nil, "56.58365208333", "24.22884694444", nil, nil]}},
    {"KOA", "koa/hires.csv", 200, "text/plain; charset=UTF-8",
     ["koaid", "instrume", "targname", "ra", "dec", "date_obs", "progtitl"],
     {0,
      [
        "HI.19941118.65412.fits",
        "HIRES Spectrograph",
        nil,
        "15.84556",
        "70.26828",
        "1994-11-18 00:00:00",
        "Program Title Not Found"
      ]}},
    {"VizieR", "vizier/hip_main.csv", 200, "text/csv;charset=UTF-8",
     ["HIP", "RAICRS", "DEICRS", "Vmag", "Plx", "B-V", "SpType"],
     {0, ["1", "9.1185E-4", "1.08901332", "9.1", "3.54", "0.482", "F5"]}},
    {"SIMBAD", "simbad/basic.csv", 200, "text/csv;charset=UTF-8",
     ["main_id", "ra", "dec", "otype", "sp_type", "plx_value"],
     {3, ["Cl* Melotte   22     VM      13", "56.675", "24.1", "*", nil, nil]}},
    {"ESO", "eso/obscore.csv", 200, "text/csv",
     ["obs_id", "target_name", "s_ra", "s_dec", "instrument_name", "dataproduct_type", "em_min"],
     {0,
      ["962640", "28Tau", "57.296784", "24.13606", "XSHOOTER", "spectrum", "5.336599999999999E-7"]}}
  ]

  # {service, fixture, status, Content-Type, columns, row count, first row}.
  # The first rows are as PyVO 1.9.1 reads them, with ADR 0007's nil for an
  # empty string. VizieR and SIMBAD have no VOTable fixture yet.
  @votable_results [
    {"GAVO", "gavo/hipparcos.xml", 200, "application/x-votable+xml",
     ["hipno", "ra", "dec", "vmag", "parallax", "SpType"], 5,
     [1, 9.1185e-4, 1.08901332, 9.100000381469727, 9.833332796915784e-7, "F5"]},
    {"GAVO's Gaia DR3", "gavo/pleiades.xml", 200, "application/x-votable+xml",
     ["source_id", "ra", "dec", "parallax", "phot_g_mean_mag"], 5,
     [
       66_526_127_137_440_128,
       57.29068893293528,
       24.053211829998986,
       8.118448257446289,
       3.6157946586608887
     ]},
    {"IRSA", "irsa/columns.xml", 200, "application/x-votable+xml",
     ["table_name", "column_name", "datatype", "unit", "description"], 5,
     ["fp_psc", "ra", "double", "deg", "right ascension (J2000 decimal deg)"]},
    {"NED", "ned/objdir.xml", 200, "application/x-votable+xml;charset=UTF-8",
     ["prefname", "prefphytype", "ra", "dec", "z", "zflag"], 5,
     ["2XMM J034620.0+241343", nil, 56.58365208333, 24.22884694444, nil, nil]},
    {"KOA", "koa/hires.xml", 200, "text/xml",
     ["koaid", "instrume", "targname", "ra", "dec", "date_obs", "progtitl"], 5,
     [
       "HI.19941118.65412.fits",
       "HIRES Spectrograph",
       nil,
       15.84556,
       70.26828,
       "1994-11-18 00:00:00",
       "Program Title Not Found"
     ]},
    {"ESO", "eso/obscore.xml", 200, "application/x-votable+xml",
     ["obs_id", "target_name", "s_ra", "s_dec", "instrument_name", "dataproduct_type", "em_min"],
     5, ["962640", "28Tau", 57.296784, 24.13606, "XSHOOTER", "spectrum", 5.336599999999999e-7]},
    {"MAST", "mast/tables.xml", 200, "text/xml; charset=utf-8", ["table_name"], 3,
     ["tap_schema.schemas"]}
  ]

  # {service, fixture, status, Content-Type, message}
  @service_errors [
    {"the NASA Exoplanet Archive", "exoplanet_archive/syntax_error.xml", 400, "application/xml",
     "Query is not a SELECT statemement."},
    {"IRSA", "irsa/syntax_error.xml", 200, "text/xml",
     "UsageFault: BAD_REQUEST: Invalid or unsupported ADQL query string. See TAP documentation here: https://irsa.ipac.caltech.edu/docs/program_interface/TAP.html"},
    {"NED", "ned/syntax_error.xml", 400, "application/xml;charset=UTF-8",
     ~s(Incorrect ADQL query:  Encountered "SELEC". Was expecting: "SELECT")},
    {"VizieR", "vizier/syntax_error.xml", 400, "application/xml;charset=UTF-8",
     ~s(Incorrect ADQL query:  Encountered "SELEC". Was expecting: "SELECT")},
    {"SIMBAD", "simbad/syntax_error.xml", 400, "application/xml;charset=UTF-8",
     ~s(Incorrect ADQL query:  Encountered "SELEC". Was expecting: "SELECT")},
    {"ESO", "eso/syntax_error.xml", 400, "application/xml",
     ~s(Encountered "SELEC". Was expecting: "SELECT")},
    {"KOA", "koa/syntax_error.txt", 400, "text/plain; charset=UTF-8",
     "Query is not a SELECT statemement."},
    {"MAST", "mast/syntax_error.xml", 400, "text/xml; charset=utf-8",
     ~s(Exception translating ADQL:  Encountered "SELEC". Was expecting one of: "(" "SELECT" "WITH")}
  ]

  describe "CSV results" do
    for {service, fixture, status, content_type, columns, {index, row}} <- @csv_results do
      test "reads #{service}'s CSV" do
        assert {:ok, %Result{columns: columns, rows: rows}} =
                 respond(unquote(fixture), unquote(status), unquote(content_type))

        assert columns == unquote(columns)
        assert length(rows) == 5
        assert Enum.at(rows, unquote(index)) == unquote(row)
      end
    end

    # CADC answers the POST with a 303 to the job's result (TAP 1.1 §2.1).
    @tag :capture_log
    test "reads CADC's CSV after its redirect" do
      Req.Test.stub(SpaceTAP, fn
        %Plug.Conn{method: "POST"} = conn ->
          redirect(conn, 303, "https://tap.example.org/tap/sync/job/run")

        %Plug.Conn{method: "GET"} = conn ->
          send_fixture(conn, "cadc/obscore.csv", 200, "text/csv; header=present")
      end)

      assert {:ok, %Result{columns: columns, rows: rows}} = query()

      assert columns ==
               [
                 "obs_id",
                 "obs_collection",
                 "target_name",
                 "s_ra",
                 "s_dec",
                 "instrument_name",
                 "em_min"
               ]

      assert length(rows) == 5

      assert hd(rows) == [
               "SCLA_056.746+24.113",
               "SUBARUCADC",
               "M45 5",
               "56.7461695677341",
               "24.113327777113355",
               "Suprime-Cam",
               "6.801500000000001E-7"
             ]
    end
  end

  describe "VOTable results" do
    for {service, fixture, status, content_type, columns, row_count, first_row} <-
          @votable_results do
      test "reads #{service}'s VOTable" do
        assert {:ok, %Result{columns: columns, rows: rows, overflow: false}} =
                 respond(unquote(fixture), unquote(status), unquote(content_type),
                   format: :votable
                 )

        assert columns == unquote(columns)
        assert length(rows) == unquote(row_count)
        assert hd(rows) === unquote(first_row)
      end
    end

    @tag :capture_log
    test "reads CADC's VOTable after its redirect" do
      Req.Test.stub(SpaceTAP, fn
        %Plug.Conn{method: "POST"} = conn ->
          redirect(conn, 303, "https://tap.example.org/tap/sync/job/run")

        %Plug.Conn{method: "GET"} = conn ->
          send_fixture(
            conn,
            "cadc/obscore.xml",
            200,
            "application/x-votable+xml; serialization=tabledata"
          )
      end)

      assert {:ok, %Result{columns: columns, rows: rows, overflow: false}} =
               query(format: :votable)

      assert columns ==
               [
                 "obs_id",
                 "obs_collection",
                 "target_name",
                 "s_ra",
                 "s_dec",
                 "instrument_name",
                 "em_min"
               ]

      assert length(rows) == 5

      assert hd(rows) === [
               "u63e0204r",
               "HST",
               "NPL38",
               56.96050459498824,
               23.913671015486443,
               "WFPC2/PC",
               7.9373e-7
             ]
    end
  end

  # Gaia DR4, which the Gaia archive at ESA serves in gaiadr4: five of its
  # dormant black holes, with a boolean that may be null and an array of
  # floats, and a note whose text the archive can't write in a VOTable.
  describe "Gaia DR4" do
    @dr4_columns ~w(source_id gaia_black_hole_name confidence_level period m2 tuwe_uncertainty_rescaled correlations)

    test "reads Gaia DR4's CSV, whose arrays are text" do
      assert {:ok, %Result{columns: @dr4_columns, rows: rows}} =
               respond("gaia/dr4_black_holes.csv", 200, "text/csv")

      assert Enum.map(rows, &Enum.take(&1, 6)) == [
               [
                 "269409795101728128",
                 "Gaia-BH5",
                 "1",
                 "1174.4639366795275",
                 "12.835689",
                 "false"
               ],
               ["4318465066420528000", "Gaia-BH3", "1", "4399.626539833355", "31.10715", nil],
               ["4373465352415301632", "Gaia-BH1", "1", "185.4246044954436", "8.687158", "false"],
               ["5870569352746779008", "Gaia-BH2", "1", "1276.854336727877", "8.894641", "false"],
               ["6081751760764752640", "Gaia-BH4", "1", "1.8777949251220063", "8.290957", nil]
             ]

      assert Enum.all?(rows, &match?("(" <> _rest, List.last(&1)))
    end

    test "reads Gaia DR4's VOTable, with a boolean that may be null and an array of floats" do
      assert {:ok, %Result{columns: @dr4_columns, rows: rows, overflow: false}} =
               respond("gaia/dr4_black_holes.xml", 200, "application/x-votable+xml",
                 format: :votable
               )

      assert Enum.map(rows, &Enum.take(&1, 4)) == [
               [269_409_795_101_728_128, "Gaia-BH5", 1, 1174.4639366795275],
               [4_318_465_066_420_528_000, "Gaia-BH3", 1, 4399.626539833355],
               [4_373_465_352_415_301_632, "Gaia-BH1", 1, 185.4246044954436],
               [5_870_569_352_746_779_008, "Gaia-BH2", 1, 1276.854336727877],
               [6_081_751_760_764_752_640, "Gaia-BH4", 1, 1.8777949251220063]
             ]

      assert Enum.map(rows, &Enum.at(&1, 5)) == [false, nil, false, false, nil]
      assert Enum.map(rows, &length(List.last(&1))) == [66, 91, 91, 91, 91]
      assert rows |> Enum.flat_map(&List.last/1) |> Enum.all?(&is_float/1)
    end

    # The archive writes each character of a char as one byte, the last byte
    # of its code point, so γ (U+03B3) arrives as 0xB3, which isn't ASCII
    # (VOTable 1.5 §6) and can't be told from ³ in Latin-1. Its CSV is UTF-8.
    test "returns a decode error for Gaia's VOTable whose text has a byte that isn't ASCII" do
      assert {:error, %Error{type: :decode_error, status: 200, message: message}} =
               respond("gaia/dr4_notes.xml", 200, "application/x-votable+xml", format: :votable)

      assert message =~ ~s(row 1, field "notes")
      assert message =~ "is not a valid char"
    end

    test "reads the same text from Gaia's CSV" do
      assert {:ok, %Result{columns: ["source_id", "notes"], rows: [row]}} =
               respond("gaia/dr4_notes.csv", 200, "text/csv")

      assert row == [
               "5885805285333049856",
               "Classified as Be or γ Cas-type variable by the Gaia variability pipeline."
             ]
    end
  end

  describe "error documents" do
    for {service, fixture, status, content_type, message} <- @service_errors do
      test "returns #{service}'s error document as a service error" do
        assert respond(unquote(fixture), unquote(status), unquote(content_type)) ==
                 {:error,
                  %Error{type: :service_error, status: unquote(status), message: unquote(message)}}
      end
    end

    # CADC sends its error as plain text with HTTP 400 after its redirect. The
    # message is a CSV field, quotes included, because CSV was requested.
    @tag :capture_log
    test "returns CADC's plain-text error, sent after its redirect, as a service error" do
      Req.Test.stub(SpaceTAP, fn
        %Plug.Conn{method: "POST"} = conn ->
          redirect(conn, 303, "https://tap.example.org/tap/sync/job/run")

        %Plug.Conn{method: "GET"} = conn ->
          send_fixture(conn, "cadc/syntax_error.txt", 400, "text/plain")
      end)

      assert {:error, %Error{type: :service_error, status: 400, message: message}} = query()
      assert message =~ ~r/\A"ADQL syntax error: Encountered "" <S_IDENTIFIER> ""SELEC """"/
    end
  end

  describe "responses that aren't CSV" do
    test "returns a decode error for MAST, which sends VOTable when CSV is requested" do
      assert respond("mast/tables.xml", 200, "text/xml; charset=utf-8") ==
               {:error,
                %Error{
                  type: :decode_error,
                  status: 200,
                  message:
                    "expected text/csv, got text/xml: the response is a VOTable, pass format: :votable to read it"
                }}
    end

    # Gaia redirects http:// to https:// with a 302, which Req follows with a
    # GET that carries no query (RFC 9110 §15.4.3). Gaia answers it with its
    # list of async jobs.
    @tag :capture_log
    test "returns a decode error for Gaia's job list, its answer after an http:// redirect" do
      Req.Test.stub(SpaceTAP, fn
        %Plug.Conn{method: "POST"} = conn ->
          redirect(conn, 302, "https://tap.example.org/tap/sync")

        %Plug.Conn{method: "GET"} = conn ->
          send_fixture(conn, "gaia/sync_get.xml", 200, "text/xml;charset=UTF-8")
      end)

      assert query() ==
               {:error,
                %Error{
                  type: :decode_error,
                  status: 200,
                  message: "expected text/csv, got text/xml"
                }}
    end
  end

  #####################
  # Private functions #
  #####################

  defp query(opts \\ []) do
    SpaceTAP.query(
      "https://tap.example.org/tap",
      "SELECT 1",
      [req_options: [plug: {Req.Test, SpaceTAP}]] ++ opts
    )
  end

  defp respond(fixture, status, content_type, opts \\ []) do
    Req.Test.stub(SpaceTAP, &send_fixture(&1, fixture, status, content_type))
    query(opts)
  end

  defp send_fixture(conn, fixture, status, content_type) do
    conn
    |> Plug.Conn.put_resp_header("content-type", content_type)
    |> Plug.Conn.send_resp(status, File.read!(Path.join(@fixtures, fixture)))
  end

  defp redirect(conn, status, location) do
    conn
    |> Plug.Conn.put_resp_header("location", location)
    |> Plug.Conn.send_resp(status, "")
  end
end
