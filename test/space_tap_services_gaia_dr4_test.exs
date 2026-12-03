defmodule SpaceTAPServicesGaiaDR4Test do
  # Gaia DR4, which the Gaia archive at ESA serves in gaiadr4, checked live
  # like the other services: the queries of the dr4_* fixtures in
  # test/fixtures/gaia, also against PyVO, the tables of gaiadr4 and the
  # columns of one, and the text the archive can't write in a VOTable. Like
  # the other services tests, a failure is a reason to look into the archive,
  # so they run with `mix test.services`. The module isn't async: it runs
  # after the others, so the archive gets one request at a time from it
  # rather than more beside the Gaia entry of the services tests.
  use ExUnit.Case, async: false

  alias SpaceTAP.{Column, Error, Result, Table}
  alias SpaceTAP.Test.{Pyvo, Services}

  @moduletag :services
  @moduletag :capture_log
  @moduletag timeout: 300_000

  @url "https://gea.esac.esa.int/tap-server/tap"

  @black_holes "SELECT source_id, gaia_black_hole_name, confidence_level, period, m2, tuwe_uncertainty_rescaled, correlations FROM gaiadr4.bh_two_body_orbit WHERE gaia_black_hole_name IN ('Gaia-BH1', 'Gaia-BH2', 'Gaia-BH3', 'Gaia-BH4', 'Gaia-BH5') ORDER BY source_id"
  @columns ~w(source_id gaia_black_hole_name confidence_level period m2 tuwe_uncertainty_rescaled correlations)

  @notes "SELECT source_id, notes FROM gaiadr4.bh_two_body_orbit WHERE source_id = 5885805285333049856"

  test "answers the query of dr4_black_holes.csv as its fixture does" do
    assert {:ok, %Result{columns: @columns, rows: rows}} =
             SpaceTAP.query(@url, @black_holes, req_options: Services.req_options())

    assert length(rows) == 5
  end

  test "answers it with VOTable as dr4_black_holes.xml does" do
    assert {:ok, %Result{columns: @columns, rows: rows, overflow: false}} =
             SpaceTAP.query(@url, @black_holes,
               format: :votable,
               req_options: Services.req_options()
             )

    assert length(rows) == 5
  end

  test "lists the tables of gaiadr4" do
    assert {:ok, tables} =
             SpaceTAP.tables(@url, schema: "gaiadr4", req_options: Services.req_options())

    assert Enum.all?(tables, &match?(%Table{schema: "gaiadr4"}, &1))
    names = Enum.map(tables, & &1.name)
    assert "gaiadr4.bh_two_body_orbit" in names
    assert "gaiadr4.nearest_stars_dynamics" in names
  end

  test "lists the columns of gaiadr4.bh_two_body_orbit" do
    assert {:ok, columns} =
             SpaceTAP.columns(@url, "gaiadr4.bh_two_body_orbit",
               req_options: Services.req_options()
             )

    assert %Column{} = Enum.find(columns, &(&1.name == "gaia_black_hole_name"))
  end

  # The archive writes γ (U+03B3) in a char as the byte 0xB3, which isn't
  # ASCII (VOTable 1.5 §6), as dr4_notes.xml shows. The test notices when it
  # writes the text in a way that can be read.
  test "still writes a note that isn't ASCII in a way a VOTable can't hold, and in CSV" do
    assert {:error, %Error{type: :decode_error, status: 200, message: message}} =
             SpaceTAP.query(@url, @notes, format: :votable, req_options: Services.req_options())

    assert message =~ "is not a valid char"

    assert {:ok, %Result{rows: [[_source_id, note]]}} =
             SpaceTAP.query(@url, @notes, req_options: Services.req_options())

    assert note =~ "γ Cas-type"
  end

  describe "against PyVO" do
    if reason = Pyvo.skip_reason() do
      @describetag skip: reason
    end

    test "reads the query of dr4_black_holes as PyVO does" do
      Pyvo.assert_parity(@url, @black_holes, req_options: Services.req_options())
    end

    # The list of every table is a :decode_error at the archive, so the
    # tables aren't compared.
    test "lists the columns of gaiadr4.bh_two_body_orbit and the availability as PyVO does" do
      Pyvo.assert_metadata_parity(@url, "gaiadr4.bh_two_body_orbit",
        tables: false,
        req_options: Services.req_options()
      )
    end
  end
end
