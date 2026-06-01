# frozen_string_literal: true

module TrailingApy
  module AssetPriceProviders
    class Base
      # Returns an array of { week_start: Date, price: BigDecimal }
      # Price in USD
      def weekly_prices(from_date:, to_date:)
        raise NotImplementedError, "#{self.class} must implement #weekly_prices"
      end

      # Returns current price in USD
      def current_price
        raise NotImplementedError, "#{self.class} must implement #current_price"
      end

      def asset_name
        raise NotImplementedError, "#{self.class} must implement #asset_name"
      end

      private

      def weeks_between(from_date, to_date)
        weeks = []
        current = from_date.beginning_of_week(:monday)
        while current <= to_date
          weeks << current
          current += 1.week
        end
        weeks
      end
    end
  end
end
