# frozen_string_literal: true

require_relative '../game_error'
require_relative 'base'
require_relative 'program_enable'

module Engine
  module Action
    class ProgramBuyShares < ProgramEnable
      attr_accessor :from_market, :goal_met_at_set
      attr_reader :corporation, :until_condition, :sources, :auto_pass_after, :unconditional

      REQUIRED_ARGS = %i[corporation until_condition].freeze
      SOURCES = %i[ipo market treasury].freeze

      def initialize(entity, corporation:, until_condition:, from_market: false, sources: nil,
                     auto_pass_after: false, unconditional: false)
        super(entity)
        @corporation = corporation
        # Either float, or number of shares the player should have to exit the condition.
        @until_condition = until_condition
        @from_market = from_market
        @sources = sources&.map do |source|
          source = source.to_sym
          raise ActionError, "Unknown share source: #{source}" unless SOURCES.include?(source)

          source
        end
        @auto_pass_after = auto_pass_after
        @unconditional = unconditional
        @goal_met_at_set = false
      end

      def goal_met?(entity)
        if @until_condition == 'float'
          @corporation.floated? || @corporation.percent_to_float.zero?
        else
          entity.num_shares_of(@corporation, ceil: false) >= @until_condition
        end
      end

      def self.h_to_args(h, game)
        {
          corporation: game.corporation_by_id(h['corporation']),
          until_condition: h['until_condition'],
          from_market: h['from_market'],
          sources: h['sources']&.map(&:to_sym),
          auto_pass_after: h['auto_pass_after'],
          unconditional: h['unconditional'],
        }
      end

      def args_to_h
        args = {
          'corporation' => @corporation.id,
          'until_condition' => @until_condition,
          'from_market' => @from_market,
        }
        args['sources'] = @sources.map(&:to_s) if @sources
        args['auto_pass_after'] = @auto_pass_after
        args['unconditional'] = @unconditional
        args
      end

      def to_s
        source = if @sources
                   @sources.map { |s| source_name(s) }.join(' then ')
                 elsif @from_market
                   'market'
                 else
                   'IPO'
                 end
        condition = @until_condition == 'float' ? 'floated' : "#{@until_condition} shares"
        unconditionally = @unconditional ? ', unconditionally' : ''
        suffix = @auto_pass_after ? ', then auto pass' : ''
        "Buy #{corporation.name} from #{source} until #{condition}#{unconditionally}#{suffix}"
      end

      def source_name(source)
        case source
        when :market
          'market'
        when :treasury
          'Treasury'
        when :ipo
          'IPO'
        else
          raise ActionError, "Unknown share source: #{source}"
        end
      end

      def disable?(game)
        !game.round.stock?
      end
    end
  end
end
