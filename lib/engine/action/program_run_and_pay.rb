# frozen_string_literal: true

require_relative 'base'
require_relative 'program_enable'

module Engine
  module Action
    class ProgramRunAndPay < ProgramEnable
      attr_reader :corporation, :until_condition, :phase, :last_operated

      REQUIRED_ARGS = %i[corporation until_condition phase].freeze
      UNTIL_CONDITIONS = %w[turn phase end].freeze

      def initialize(entity, corporation:, until_condition:, phase:, last_operated: nil)
        super(entity)
        @corporation = corporation
        @until_condition = until_condition
        @phase = phase
        @last_operated = last_operated
      end

      def self.h_to_args(h, game)
        {
          corporation: game.corporation_by_id(h['corporation']),
          until_condition: h['until_condition'],
          phase: h['phase'],
          last_operated: h['last_operated'],
        }
      end

      def args_to_h
        {
          'corporation' => @corporation.id,
          'until_condition' => @until_condition,
          'phase' => @phase,
          'last_operated' => @last_operated,
        }
      end

      def to_s
        "Run last routes and pay out for #{@corporation.name} #{until_description}"
      end

      def until_description
        case @until_condition
        when 'turn' then 'for its next operating turn'
        when 'phase' then "until phase #{@phase} ends"
        else 'until the end of the game'
        end
      end

      def disable?(game)
        presidency_lost? || phase_ended?(game) || ran_once?
      end

      def presidency_lost?
        @corporation.owner != @entity
      end

      def phase_ended?(game)
        @until_condition == 'phase' && game.phase.name != @phase
      end

      def ran_once?
        @until_condition == 'turn' && @corporation.last_operated != @last_operated
      end
    end
  end
end
