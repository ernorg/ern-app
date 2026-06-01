# frozen_string_literal: true

module TrailingApy
  module YieldProviders
    class Base
      # Returns an array of { week_start: Date, apy: BigDecimal }
      # APY as decimal (e.g., 0.0341 for 3.41%)
      def weekly_apy_series(asset:, from_date:, to_date:)
        raise NotImplementedError, "#{self.class} must implement #weekly_apy_series"
      end

      # Returns live gross APY as a percentage (e.g. 3.41 for 3.41%).
      def current_apy(asset:)
        raise NotImplementedError, "#{self.class} must implement #current_apy"
      end

      def provider_name
        raise NotImplementedError, "#{self.class} must implement #provider_name"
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
