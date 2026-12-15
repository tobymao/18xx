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

          # A minor has no Share records for its owner, so the base per-holder lookup
          # always finds nothing to pay; pay the owner directly instead.
          def payout_shares(entity, revenue)
            if entity.minor?
              owner = entity.owner
              return unless owner

              @game.bank.spend(revenue, owner, check_positive: false)
              log_payout_shares(entity, revenue, revenue, "#{@game.format_currency(revenue)} to #{owner.name}")
              return
            end

            super
          end

          # Half of revenue rounds down to the nearest $10 per share and stays in
          # treasury; the rest splits evenly across the shares. Any shares the
          # corporation itself effectively holds (open market, treasury, etc.) are
          # credited back to it automatically via the base holder_for_corporation path.
          def half(entity, revenue)
            shares = entity.total_shares
            corp = (revenue / 2.0 / shares).floor * shares
            { corporation: corp, per_share: payout_per_share(entity, revenue - corp) }
          end

          # A minor's single share makes this the same formula as `half`.
          def split(entity, revenue)
            half(entity, revenue)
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
