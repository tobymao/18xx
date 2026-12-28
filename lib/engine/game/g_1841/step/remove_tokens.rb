# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1841
      module Step
        class RemoveTokens < Engine::Step::Base
          def description
            'Choose token to remove'
          end

          def actions(entity)
            return [] unless entity == pending_entity

            actions = ['remove_token']
            actions << 'pass' if pending_count >= pending_min
            actions
          end

          def active?
            pending_entity
          end

          def active_entities
            [pending_entity]
          end

          def pending_entity
            pending_removal[:entity]
          end

          def pending_hexes
            pending_removal[:hexes]
          end

          def pending_corporations
            pending_removal[:corporations]
          end

          def pending_count
            pending_removal[:count]
          end

          def pending_min
            pending_removal[:min]
          end

          def pending_max
            pending_removal[:max]
          end

          def pending_oo
            pending_removal[:oo] || false
          end

          def pending_removal
            @round.pending_removals&.first || {}
          end

          def round_state
            {
              pending_removals: [],
            }
          end

          def can_replace_token?(entity, token)
            available_hex(entity, token.city.hex) && pending_corporations.include?(token.corporation)
          end

          def help
            target = pending_removal[:target]
            return '' unless target

            corpa, corpb = pending_corporations
            if pending_oo
              return "#{corpa.name} and #{corpb.name} both have a token in #{pending_hexes.first.location_name}. " \
                     'Click the one to remove.'
            end

            duplicates = pending_removal[:duplicate_hexes]
            board_a, charter_a = token_counts(corpa)
            board_b, charter_b = token_counts(corpb)
            charter_b -= duplicates.size
            board = board_a + board_b
            total = board + charter_a + charter_b
            keep = @game.merger_token_limit(total)

            lines = duplicates.map { |hex| "Both had a token in #{hex.location_name || hex.id}, so one was removed." }
            lines << "#{token_line(corpa, board_a, charter_a)}."
            lines << "#{token_line(corpb, board_b, charter_b)}."
            limit = ", but can keep only #{keep}" if total > keep
            lines << "#{token_line(target, board, total - board, limit)}."
            lines.concat(choice_lines(board, total, keep))
          end

          def token_counts(corporation)
            board = corporation.tokens.count(&:used)
            [board, corporation.tokens.size - board]
          end

          def token_line(corporation, board, charter, limit = nil)
            total = board + charter
            "#{corporation.name} has #{total} #{@game.token_word(total)}#{limit}: " \
              "#{board.zero? ? 'none' : board} on the board and #{charter.zero? ? 'none' : charter} on its charter"
          end

          def choice_lines(board, total, keep)
            required = pending_min - pending_count
            if required.positive?
              pronoun = required == 1 ? 'it' : 'them'
              return ["Click at least #{required} #{@game.token_word(required)} on the map to remove #{pronoun} from the game."]
            end

            if total > keep
              from_charter = " and #{keep - board} from the charter" if keep > board
              pass_line = "- Click Pass to keep the #{board} on the board#{from_charter}."
              instead = ' and keep one from the charter instead'
            else
              pass_line = "- Click Pass to keep all #{keep}."
            end
            ['You can:', pass_line, "- Click a token on the map to remove it from the game#{instead}."]
          end

          def pass!
            super
            return unless active?

            oo = pending_oo
            @round.pending_removals.shift
            return @game.merger_tokens_finish if oo

            @game.merger_finish
          end

          def process_remove_token(action)
            entity = action.entity
            city = action.city
            token = city.tokens[action.slot]
            hex = city.hex
            raise GameError, "Cannot remove #{token.corporation.name} token" unless can_replace_token?(entity, token)

            city_tokens = pending_corporations.first.tokens.select { |t| t.used && t.city.city? && !t.city.pass? }
            city_tokens.concat(pending_corporations.last.tokens.select { |t| t.used && t.city.city? && !t.city.pass? })
            city_tokens.compact!

            raise GameError, 'Cannot remove last non-pass token' if city_tokens.one? && token == city_tokens[0]

            @log << "#{entity.name} removes #{token.corporation.name} token from #{hex.name} (#{hex.location_name})"
            token.destroy!

            count = @round.pending_removals[0][:count] + 1
            @round.pending_removals[0][:count] = count

            return if count < pending_max

            oo = pending_oo
            @round.pending_removals.shift
            return @game.merger_tokens_finish if oo

            @game.merger_finish
          end

          def available_hex(entity, hex)
            return false unless entity == pending_entity

            pending_hexes.include?(hex)
          end
        end
      end
    end
  end
end
