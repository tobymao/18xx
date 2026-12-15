# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G2038
      module Step
        class Dividend < Engine::Step::Dividend
          CORP_DIVIDEND_TYPES = %i[payout half withhold].freeze
          MINOR_DIVIDEND_TYPES = %i[split withhold].freeze

          def dividend_types
            current_entity.minor? ? MINOR_DIVIDEND_TYPES : CORP_DIVIDEND_TYPES
          end

          # The base engine's payout_shares/dividends_for_entity re-derive
          # per_share from a revenue figure and ceil it *per holder*, which
          # for a fractional rate (e.g. $9.50) gives a 1-share holder $10
          # (ceil of 9.50) but a 2-share holder $19 (exact, no rounding
          # needed) -- two different effective per-share rates out of the
          # same dividend. Per the user's rule -- "for partial payouts you
          # round down for the company and up for the players" -- the rate
          # itself must be a single whole dollar figure shared by every
          # holder, not a per-holder ceil of a fractional rate. half below
          # computes that uniform rate once and how much it actually costs
          # to pay every real holder (shareholder_payout_total, since bank-
          # held IPO shares and open-market shares -- not in
          # players/corporations -- never get paid regardless of
          # capitalization type); the corporation absorbs whatever's left
          # of revenue. This can't be `super` plus a few extra lines: base's
          # own process_dividend computes its call to payout_shares as
          # `revenue - payout[:corporation]` inline, before any subclass
          # gets a chance to intervene, so the already-rounded per_share
          # value has to be threaded through from here instead.
          def process_dividend(action)
            entity = action.entity
            revenue = total_revenue
            subsidy = total_subsidy
            kind = action.kind.to_sym
            payout = dividend_options(entity)[kind]

            entity.operating_history[[@game.turn, @round.round_num]] =
              OperatingInfo.new(routes, action, revenue, @round.laid_hexes)

            @game.close_companies_on_event!(entity, 'ran_ship') unless @round.routes.empty?
            entity.trains.each { |ship| ship.operated = true }
            rust_obsolete_trains!(entity)
            @round.routes = []
            @round.extra_revenue = 0

            log_run_payout(entity, kind, revenue, subsidy, action, payout)

            payout_corporation(payout[:corporation] + subsidy, entity)
            payout_shares(entity, payout[:per_share]) if payout[:per_share].positive?

            change_share_price(entity, payout)
            pass!
          end

          # A minor has no Share records for its owner, so the base per-holder lookup
          # always finds nothing to pay; pay the owner directly instead.
          def payout_shares(entity, per_share)
            if entity.minor?
              owner = entity.owner
              return unless owner

              @game.bank.spend(per_share, owner, check_positive: false)
              log_payout_shares(entity, per_share, per_share, "#{@game.format_currency(per_share)} to #{owner.name}")
              return
            end

            payouts = {}
            (@game.players + @game.corporations).each { |payee| payout_entity(entity, payee, per_share, payouts) }

            receivers = payouts
                          .sort_by { |_r, c| -c }
                          .map { |receiver, cash| "#{@game.format_currency(cash)} to #{receiver.name}" }.join(', ')

            log_payout_shares(entity, payouts.values.sum, per_share, receivers)
          end

          def shareholder_payout_total(entity, per_share)
            (@game.players + @game.corporations).sum { |payee| dividends_for_entity(entity, payee, per_share) }
          end

          # per_share is ceiled once, globally, to a whole dollar; the corporation keeps
          # whatever's left after actually paying every real holder that rate.
          def half(entity, revenue)
            per_share = (revenue / 2.0 / entity.total_shares).ceil
            { corporation: revenue - shareholder_payout_total(entity, per_share), per_share: per_share }
          end

          # Owner gets half (rounded up, same convention as `half`), treasury keeps the rest.
          def split(entity, revenue)
            player_share = (revenue / 2.0).ceil
            { corporation: revenue - player_share, per_share: payout_per_share(entity, player_share) }
          end

          def share_price_change(entity, shareholders_revenue)
            return {} if entity.minor?
            return super if shareholders_revenue.zero? || shareholders_revenue != total_revenue

            { share_direction: :right, share_times: 2 }
          end

          def log_run_payout(entity, kind, revenue, subsidy, _action, payout)
            if entity.minor?
              case kind
              when :split
                player_amount = payout[:per_share]
                corp_amount = payout[:corporation]
                @log << "#{entity.name} splits #{@game.format_currency(revenue)}: "\
                        "#{@game.format_currency(player_amount)} to owner, "\
                        "#{@game.format_currency(corp_amount)} to treasury"
              when :withhold
                @log << "#{entity.name} retains #{@game.format_currency(revenue)} in treasury"
              end
            else
              case kind
              when :payout
                @log << "#{entity.name} pays full dividend of #{@game.format_currency(revenue)}"
              when :half
                corp = payout[:corporation]
                paid = revenue - corp
                @log << "#{entity.name} pays half dividend — "\
                        "#{@game.format_currency(paid)} to shareholders, "\
                        "#{@game.format_currency(corp)} retained"
              when :withhold
                @log << "#{entity.name} withholds #{@game.format_currency(revenue)}"
              end
            end

            return unless subsidy.positive?

            @log << "#{entity.name} earns #{@game.subsidy_name} of #{@game.format_currency(subsidy)}"
          end
        end
      end
    end
  end
end
