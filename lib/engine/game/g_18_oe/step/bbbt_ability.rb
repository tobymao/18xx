# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18OE
      module Step
        class BBBTAbility < Engine::Step::Base
          MODES = %i[repar custody protect].freeze

          def start!(player, mode)
            raise GameError, 'No player can use the private' unless player
            raise GameError, "Unknown ability #{mode}" unless MODES.include?(mode)

            @player = player
            @mode = mode
          end

          def active?
            !!@mode
          end

          def blocks?
            active?
          end

          def active_entities
            return [] unless active?

            @round.stock? ? [@player] : [@round.current_operator]
          end

          def actions(entity)
            active? && entity == active_entity ? %w[choose pass] : []
          end

          def choice_available?(entity)
            entity.corporation? && !entity_choices(entity).empty?
          end

          def entity_choices(corporation)
            return {} unless active?
            return {} unless corporation&.corporation?

            case @mode
            when :repar
              return {} unless @game.reparrable_corporations(@player).include?(corporation)

              @game.par_values(corporation).to_h do |price|
                ["repar_#{price.price}", "Re-par to #{@game.format_currency(price.price)}"]
              end
            when :custody
              return {} unless @game.reserve_custodial_corporations(@player).include?(corporation)

              { 'custody' => 'Reserve share' }
            when :protect
              return {} unless @game.protected_corporations.include?(corporation)

              { 'protect' => 'Protect share value' }
            else
              {}
            end
          end

          def choice_corporations(_entity)
            case @mode
            when :repar
              @game.reparrable_corporations(@player)
            when :custody
              @game.reserve_custodial_corporations(@player)
            when :protect
              @game.protected_corporations
            else
              []
            end
          end

          def process_choose(action)
            raise GameError, 'No private ability is being used' unless active?
            raise GameError, 'Only the active player can choose' unless action.entity == active_entity

            corporation = action.target
            raise GameError, 'Choose a corporation' unless corporation&.corporation?

            apply!(corporation, action.choice)
            if @round.stock?
              buy_step.use_private_action!
              @round.players_history[action.entity.player][corporation] << action if @mode == :repar
            end
            reset
          end

          def process_pass(action)
            raise GameError, 'Only the active player can cancel' unless action.entity == active_entity

            @log << "#{@player.name} cancels #{@game.bbbt_private.name}"
            reset
          end

          def pass_description
            'Cancel'
          end

          def choice_name
            case @mode
            when :repar
              'Re-set a par value'
            when :custody
              'Reserve a share'
            when :protect
              'Protect share value'
            end
          end

          def description
            'Barclay, Bevan, Barclay and Tritton'
          end

          def hide_corporations?
            false
          end

          private

          def active_entity
            active_entities.first
          end

          def apply!(corporation, choice)
            case @mode
            when :repar
              price = @game.par_values(corporation).find { |value| choice == "repar_#{value.price}" }
              raise GameError, "Cannot re-set #{corporation.name}'s par to #{choice}" unless price

              @game.repar_corporation!(corporation, price)
            when :custody
              raise GameError, "Cannot reserve a share of #{corporation.name}" if
                choice != 'custody' || !@game.reserve_custodial_corporations(@player).include?(corporation)

              @game.reserve_custodial_share!(corporation, @player)
            when :protect
              raise GameError, "Cannot protect #{corporation.name}" if
                choice != 'protect' || !@game.protected_corporations.include?(corporation)

              @game.protect_share_value!(corporation, @player)
            else
              raise GameError, 'No private ability is being used'
            end
          end

          def reset
            @player = nil
            @mode = nil
          end

          def buy_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::BuySellParShares) }
          end
        end
      end
    end
  end
end
