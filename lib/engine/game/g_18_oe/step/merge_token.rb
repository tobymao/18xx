# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../step/tokener'
require_relative '../../../token'

module Engine
  module Game
    module G18OE
      module Step
        class MergeToken < Engine::Step::Base
          include Engine::Step::Tokener

          ACTIONS = %w[place_token pass].freeze
          PASS_THROUGH_ACTIONS = %w[choose pass].freeze
          TAKE = 'take'

          def actions(entity)
            return [] unless entity == current_entity

            pass_through_pending? ? PASS_THROUGH_ACTIONS : ACTIONS
          end

          def description
            pass_through_pending? ? 'Pass-Through Token' : 'Replace Token'
          end

          def hide_corporations?
            true
          end

          def choice_available?(entity)
            entity == current_entity && pass_through_pending?
          end

          def choice_name
            "#{@game.pass_through_company(pending_token).name} token"
          end

          def choices
            return {} unless pass_through_pending?

            token = "the #{@game.pass_through_company(pending_token).name} token in #{pending_token.city.hex.name}"
            return { TAKE => "Take #{token}" } unless own_station_token(pending_token)

            { TAKE => "Return #{pending_corporation.name}'s station token and take #{token}" }
          end

          def active_entities
            return [] unless pending_acquisition

            [pending_corporation]
          end

          def pending_acquisition
            @round.pending_acquisition
          end

          def pending_minor
            pending_acquisition[:minor]
          end

          def pending_corporation
            pending_acquisition[:corporation]
          end

          def available_cities
            [pending_token.city]
          end

          def available_hex(_entity, hex)
            available_cities.map(&:hex).include?(hex)
          end

          def available_city?(_entity, city)
            available_cities.include?(city)
          end

          def can_replace_token?(entity, token)
            available_city?(entity, token.city)
          end

          def active?
            !!pending_acquisition && placed_tokens.any?
          end

          def pass_description
            'Decline Token'
          end

          def pending_token
            placed_tokens.first
          end

          def process_place_token(action)
            entity = action.entity
            raise GameError, "Cannot place a token on #{action.city.hex.name}" unless available_city?(entity, action.city)

            new_token = pending_corporation.unplaced_tokens.max_by(&:price)

            extra_slot = action.city.extra_tokens.include?(pending_token)
            pending_token.remove!
            action.city.exchange_token(new_token, extra_slot: extra_slot)
            @game.clear_graph
            @game.log << "#{pending_corporation.name} replaces #{pending_minor.name} token on #{action.city.hex.name}"

            resolve_forced!
          end

          def process_choose(action)
            choice = action.choice
            raise GameError, "Invalid choice: #{choice}" unless choices.key?(choice)

            token = pending_token
            station = own_station_token(token)
            @game.return_station_token!(pending_corporation, station) if station
            @game.take_pass_through_token!(pending_corporation, token)
            resolve_forced!
          end

          def process_pass(_action)
            decline!(pending_token, 'declines')
            resolve_forced!
          end

          def resolve_forced!
            return unless pending_acquisition

            placed_tokens.select { |token| forced_decline?(token) }.each { |token| decline!(token, 'must decline') }
            close_minor! if placed_tokens.empty?
          end

          private

          def placed_tokens
            pending_minor.tokens.select(&:used)
          end

          def pass_through_pending?
            !!pending_acquisition && pending_token&.type == :pass_through
          end

          def own_station_token(token)
            token.city.hex.tile.cities.flat_map { |city| city.tokens + city.extra_tokens }.find do |hex_token|
              hex_token&.corporation == pending_corporation && hex_token.type != :pass_through
            end
          end

          def forced_decline?(token)
            return own_station_token(token) == pending_corporation.tokens.first if token.type == :pass_through

            pending_corporation.unplaced_tokens.empty? ||
              token.city.hex.tile.cities.any? { |city| city.tokened_by?(pending_corporation) }
          end

          def decline!(token, verb)
            @game.log << "#{pending_corporation.name} #{verb} #{pending_minor.name} token on #{token.city.hex.name}"
            @game.remove_token_from_play!(token)
            @game.clear_graph
          end

          def close_minor!
            @game.close_corporation(pending_minor)
            @round.pending_acquisition = nil
          end
        end
      end
    end
  end
end
