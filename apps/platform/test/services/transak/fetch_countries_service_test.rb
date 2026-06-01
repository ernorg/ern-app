# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::FetchCountriesServiceTest < ActiveSupport::TestCase
  setup do
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
  end

  test "returns sorted allowed countries" do
    stub_countries_api(body: countries_payload.to_json)

    result = Transak::FetchCountriesService.call

    assert result.success?
    assert_equal 2, result.countries.length
    assert_equal "France", result.countries.first[:name]
    assert_equal "FR", result.countries.first[:code]
    assert_equal "Portugal", result.countries.last[:name]
    assert_equal "PT", result.countries.last[:code]
  end

  test "filters out disallowed countries" do
    stub_countries_api(body: countries_payload.to_json)

    result = Transak::FetchCountriesService.call

    codes = result.countries.map { |c| c[:code] }
    assert_not_includes codes, "XX"
  end

  test "returns failure on non-200 response" do
    stub_countries_api(status: 500, body: "Internal Server Error")

    result = Transak::FetchCountriesService.call

    assert result.failed?
    assert_match(/500/, result.error)
  end

  test "returns failure on invalid JSON" do
    stub_countries_api(body: "not json")

    result = Transak::FetchCountriesService.call

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "returns failure on network error" do
    stub_request(:get, /api-stg\.transak\.com\/api\/v2\/countries/).to_timeout

    result = Transak::FetchCountriesService.call

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "skips countries with blank name or code" do
    payload = {
      response: [
        { alpha2: "", name: "No Code", isAllowed: true },
        { alpha2: "NC", name: "", isAllowed: true },
        { alpha2: "PT", name: "Portugal", isAllowed: true }
      ]
    }
    stub_countries_api(body: payload.to_json)

    result = Transak::FetchCountriesService.call

    assert result.success?
    assert_equal 1, result.countries.length
    assert_equal "PT", result.countries.first[:code]
  end

  private

  def countries_payload
    {
      response: [
        { alpha2: "PT", name: "Portugal", isAllowed: true },
        { alpha2: "FR", name: "France", isAllowed: true },
        { alpha2: "XX", name: "Blocked Country", isAllowed: false }
      ]
    }
  end

  def stub_countries_api(status: 200, body: "")
    stub_request(:get, /api-stg\.transak\.com\/api\/v2\/countries/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
