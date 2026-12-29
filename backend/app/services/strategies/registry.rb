# frozen_string_literal: true

module Strategies
  class Registry
    STRATEGIES = {
      "moving_average_crossover" => Strategies::MovingAverageCrossover,
      "rsi" => Strategies::RsiStrategy
    }.freeze

    def self.resolve(strategy_type)
      STRATEGIES.fetch(strategy_type.to_s) do
        raise ArgumentError, "Unknown strategy type '#{strategy_type}'. Supported: #{STRATEGIES.keys.join(', ')}"
      end
    end

    def self.build(strategy_type, config = {})
      resolve(strategy_type).new(config)
    end

    def self.supported_types
      STRATEGIES.keys
    end
  end
end
