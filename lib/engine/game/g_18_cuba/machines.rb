# frozen_string_literal: true

module Engine
  module Game
    module G18Cuba
      module Machines
        MACHINES = {
          yellow: { bonus: 10, prices: [25, 30, 35, 40, 40, 40, 40, 40, 40, 40] },
          green: { bonus: 20, prices: [45, 50, 55, 60, 60, 60, 60, 60] },
          brown: { bonus: 40, prices: [65, 70, 75, 80] },
        }.freeze
        MACHINE_LIMIT = 3

        def machines_setup
          @machines = {}
          @machine_charter = self.class::MACHINES.transform_values { |machine| machine[:prices].dup }
        end

        def machines(corporation)
          @machines.fetch(corporation, [])
        end

        def machine_bonus(generation)
          self.class::MACHINES[generation][:bonus]
        end

        def machine_price(generation)
          @machine_charter[generation].first
        end

        def buyable_machine_generations(corporation)
          return [] if corporation.type != :minor
          return [] if machines(corporation).size >= self.class::MACHINE_LIMIT

          self.class::MACHINES.keys.select do |generation|
            @phase.tiles.include?(generation) &&
              !@machine_charter[generation].empty? &&
              corporation.cash >= machine_price(generation)
          end
        end

        def buy_machine!(corporation, generation)
          price = @machine_charter[generation].shift
          corporation.spend(price, @bank)
          (@machines[corporation] ||= []) << generation
          @log << "#{corporation.name} buys a #{generation} machine "\
                  "(+#{format_currency(machine_bonus(generation))}) for #{format_currency(price)}"
        end

        def extra_revenue(entity, routes)
          return 0 if routes.empty?

          machines(entity).sum { |generation| machine_bonus(generation) }
        end

        def submit_revenue_str(routes, _show_subsidy)
          bonus = extra_revenue(current_entity, routes)
          return super if bonus.zero?

          "#{super} + #{format_revenue_currency(bonus)} (machines)"
        end

        def show_map_legend?
          true
        end

        def map_legends
          [:machine_legend]
        end

        def machine_legend(font_color, yellow, green, brown, *_extra_colors)
          colors = { yellow: yellow, green: green, brown: brown }
          cell = { border: "1px solid #{font_color}", padding: '0 0.3rem', textAlign: 'center' }
          [
            { style: { margin: '0.5rem 0', border: '1px solid', borderCollapse: 'collapse' } },
            [{ text: 'Machinery Charter', props: { style: cell, attrs: { colspan: 5 } } }],
            *self.class::MACHINES.map do |generation, machine|
              bonus_style = cell.merge(color: 'black', backgroundColor: colors[generation])
              price_style = @phase.tiles.include?(generation) ? bonus_style : cell.merge(opacity: '0.5')
              [
                { text: "+#{format_currency(machine[:bonus])}", props: { style: bonus_style } },
                *machine[:prices].uniq.map do |price|
                  { text: machine_space_text(generation, price), props: { style: price_style } }
                end,
              ]
            end,
          ]
        end

        def status_str(corporation)
          return if machines(corporation).empty?

          "Machines: #{machines(corporation).join(', ')}"
        end

        private

        def machine_space_text(generation, price)
          count = @machine_charter[generation].count(price)
          return '' if count.zero?

          count == 1 ? format_currency(price) : "#{format_currency(price)} ×#{count}"
        end
      end
    end
  end
end
