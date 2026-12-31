# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1832
      module Step
        class Merge < Engine::Step::Base
          ACTIONS_NO_PENDING = %w[merge pass].freeze
          ACTIONS_PENDING    = %w[choose pass].freeze

          def actions(entity)
            return [] if !entity&.corporation? || entity != current_entity

            if @round.merging
              return ACTIONS_PENDING if @round.merging[:initiator] == entity

              return []
            end

            return [] unless mergeable_corporations(entity).any?

            ACTIONS_NO_PENDING
          end

          def description
            @round.merging ? 'Choose Merger Type' : 'Merge or Take Over Another Corporation'
          end

          def choice_name
            'Merger Type'
          end

          def choices
            return {} unless @round.merging

            initiator = @round.merging[:initiator]
            target    = @round.merging[:target]
            c = {}

            if @game.can_form_system?(initiator, target)
              @game.available_systems.each do |sys|
                c["system_#{sys.id}"] = "System Formation \u2192 #{sys.name}"
              end
            end

            c['takeover'] = "Takeover #{target.name}" if takeover_open?(initiator, target)
            c
          end

          def process_merge(action)
            initiator = action.entity
            target    = action.corporation

            raise GameError, 'There is already a pending merger' if @round.merging

            unless mergeable_corporations(initiator).include?(target)
              raise GameError, "#{target.name} is not eligible to merge with #{initiator.name}"
            end

            @round.merging = { initiator: initiator, target: target }
          end

          def process_choose(action)
            raise GameError, 'No pending merger' unless @round.merging

            initiator = @round.merging[:initiator]
            target    = @round.merging[:target]
            choice    = action.choice

            if choice.start_with?('system_')
              system_id = choice.sub('system_', '')
              system = @game.corporation_by_id(system_id)
              raise GameError, "System #{system_id} is not available" unless @game.available_systems.include?(system)

              @game.perform_system_formation(initiator, target, system)
            elsif choice == 'takeover'
              raise GameError, "#{initiator.name} cannot take over #{target.name}" unless takeover_open?(initiator, target)

              @round.takeover_parties.push(initiator, target)
              if initiator.cash + initiator.owner.cash >= @game.takeover_cost(target)
                @game.perform_takeover(initiator, target)
              else
                @round.pending_takeover = { buyer: initiator, target: target }
              end
            else
              raise GameError, 'Invalid merger choice'
            end

            @round.merging = nil
            pass!
          end

          def process_pass(action)
            @round.merging = nil
            @round.passed_corporations << action.entity
            log_pass(action.entity)
            pass!
          end

          def merge_name(_entity = nil)
            'Merge or Takeover'
          end

          def show_other_players?
            true
          end

          def mergeable_type(_entity)
            'Corporations eligible for merger or takeover'
          end

          def mergeable(entity)
            mergeable_corporations(entity)
          end

          def mergeable_corporations(corp)
            return [] unless corp.floated?
            return [] unless corp.operated?

            @game.corporations.select do |c|
              next false if c == corp
              next false unless c.floated?
              next false unless c.operated?
              next false if @game.final_merger_round? && corp.owner != c.owner
              next false if !@game.can_form_system?(corp, c) && !takeover_open?(corp, c)

              @game.corps_connected?(corp, c)
            end
          end

          def takeover_open?(buyer, target)
            !@round.takeover_parties.include?(buyer) &&
              !@round.takeover_parties.include?(target) &&
              @game.can_afford_takeover?(buyer, target)
          end

          def sellable_bundles(_player, _corporation)
            []
          end

          def round_state
            { merging: nil, pending_takeover: nil, takeover_parties: [], passed_corporations: [] }
          end
        end
      end
    end
  end
end
