# frozen_string_literal: true

module TrailingApy
  module YieldProviders
    # A "do-nothing" yield provider that represents holding an asset with no
    # yield strategy applied. Returns 0% APY for every week in the range.
    #
    # Used as a baseline in the YieldBlender so the trailing-APY simulation
    # can model the portion of a contract's capital that sits idle (i.e. not
    # deployed to any lending protocol like Aave or Spark).
    class Hodl < Base
      def provider_name = "hodl"

      def current_apy(asset:) = 0.0

      def weekly_apy_series(asset:, from_date:, to_date:)
        weeks_between(from_date, to_date).map do |week_start|
          { week_start:, apy: BigDecimal("0") }
        end
      end
    end
  end
end
