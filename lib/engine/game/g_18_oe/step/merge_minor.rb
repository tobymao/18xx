# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../action/merge'
require_relative '../../../step/share_buying'
require_relative 'merge_steps'

module Engine
  module Game
    module G18OE
      module Step
        class MergeMinor < Engine::Step::Base
          include Engine::Step::ShareBuying
          include MergeSteps

          def round_state
            super.merge(merge_trains: nil, pending_acquisition: nil)
          end

          def actions(entity)
            merge_in_progress? && entity == initiator ? %w[merge pass] : []
          end

          def description
            "Merge a minor into #{mergeable_entity.name}"
          end

          def blocks?
            merge_in_progress?
          end

          def merge_in_progress?
            !!@round.merge_target
          end

          def active_entities
            return [] unless merge_in_progress?

            [initiator]
          end

          def initiator
            @round.merge_initiator
          end

          def mergeable_entity
            @round.merge_target
          end

          def mergeable_entities
            @game.merge_minors(initiator, mergeable_entity)
          end

          def mergeable_type(major)
            "Minors that can merge into #{major.name}"
          end

          def merge_action
            'Merge'
          end

          def merge_actor
            initiator
          end

          def merge_side_payment?
            mergeable_entities.any? { |minor| merge_payment?(mergeable_entity, minor) }
          end

          def merge_deal_text(major, minor, price: nil, payer: nil)
            text = "merging #{minor.name} into #{major.name}"
            return text if !price&.positive? || !payer

            payee = other_player(payer, major, minor)
            "#{text}, with #{payer.name} paying #{payee.name} #{@game.format_currency(price)}"
          end

          def pass_description
            'Cancel'
          end

          def show_other_players
            true
          end

          def can_buy?(_entity, _bundle)
            true
          end

          def can_gain?(entity, bundle, exchange: false)
            return false if !bundle || !entity
            return true if exchange

            super
          end

          def process_merge(action)
            raise GameError, 'No merge is in progress' unless merge_in_progress?
            raise GameError, "#{action.entity.name} is not merging" unless action.entity == initiator

            minor = action.corporation
            major = mergeable_entity
            raise GameError, "#{minor&.name} cannot merge into #{major.name}" unless mergeable_entities.include?(minor)

            payment = merge_payment?(major, minor)
            if payment
              validate_payment!(action, major, minor)
            elsif action.price || action.payer
              raise GameError, 'A merger within one player takes no payment'
            end

            buy_step.track_action(action, minor)
            settle_payment!(action, major, minor) if payment
            merge!(minor, major)
          end

          def merge_payment?(major, minor)
            !!minor && minor.owner != major.owner
          end

          def merge_payers(major, minor)
            [major.owner, minor.owner]
          end

          def process_pass(action)
            @log << "#{action.entity.name} cancels the merger"
            clear_merge!
          end

          def merge!(minor, major)
            share = @game.merge_share(major, minor.owner)
            cash_recipient = share&.owner == major ? major : @game.bank
            if share
              @log << "#{minor.name} merges into #{major.name}"
              @log << "#{minor.owner.name} exchanges #{minor.name} for a 10% share of #{major.name}"
              buy_shares(minor.owner, share.to_bundle, exchange: true)
            else
              @log << "#{minor.name} merges into #{major.name} by track connection; #{minor.owner.name} receives no share"
            end
            @game.minor_merged
            transfer_treasury(minor, cash_recipient)
            @round.merge_trains = { corporation: major, trains: move_trains!(minor, major) }
            @game.minor_regional_order.delete(minor)
            @round.merged_majors << major
            clear_merge!
            if @game.national?(major)
              @round.merge_trains[:trains].select { |train| @game.pullman?(train) }.each do |train|
                @game.discard_pullman!(major, train)
              end
              @game.nationalize_swift_metropolitan_train! if major.trains.include?(@game.swift_metropolitan_train)
              @game.abandon_minor!(minor)
            else
              @game.add_minor_charter!(minor, major)
              @round.pending_acquisition = { minor: minor, corporation: major }
              @round.steps.find { |step| step.is_a?(MergeToken) }.resolve_forced!
            end
          end

          private

          def validate_payment!(action, major, minor)
            payer = action.payer
            price = action.price
            raise GameError, 'The price must be a whole number of pounds' if price && !price.is_a?(Integer)

            if price.nil? || price.zero?
              raise GameError, 'There is no payer without a price' if payer

              return
            end

            raise GameError, 'The price cannot be negative' if price.negative?
            raise GameError, 'The payer must be one of the two players' unless merge_payers(major, minor).include?(payer)
            raise GameError, "#{payer.name} cannot afford that price" if price > payer.cash
          end

          def settle_payment!(action, major, minor)
            return unless action.price&.positive?

            payee = other_player(action.payer, major, minor)
            action.payer.spend(action.price, payee)
            @log << "#{action.payer.name} pays #{payee.name} #{@game.format_currency(action.price)}"
          end

          def other_player(player, major, minor)
            merge_payers(major, minor).find { |candidate| candidate != player }
          end

          def clear_merge!
            @round.merge_target = nil
            @round.merge_initiator = nil
          end

          def transfer_treasury(source, destination)
            return unless source.cash.positive?

            @log << "#{destination.name} takes #{@game.format_currency(source.cash)} from #{source.name} remaining cash"

            source.spend(source.cash, destination)
          end

          def move_trains!(minor, major)
            trains = if @game.national?(major) && minor == @game.minor_m
                       minor.trains.reject { |train| @game.pullman?(train) }
                     else
                       minor.trains.dup
                     end
            return [] if trains.empty?

            trains.each { |train| @game.buy_train(major, train, :free) }
            @log << "#{major.name} takes #{trains.map(&:name).join(', ')} from #{minor.name}"
            trains
          end
        end
      end
    end
  end
end
