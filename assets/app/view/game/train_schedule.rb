# frozen_string_literal: true

require 'lib/settings'
require 'view/game/rust_schedule'

module View
  module Game
    class TrainSchedule < Snabberb::Component
      include Lib::Settings
      include RustSchedule

      needs :game

      def price_str_class
        max_size = @game.depot.upcoming.group_by(&:name).map do |_name, trains|
          trains.first.names_to_prices.keys.size
        end.max
        max_size == 1 ? '.right' : ''
      end

      def rusts_by_variant?(schedules)
        triggers = schedules.values.flat_map(&:keys)
        @game.depot.upcoming.any? { |train| train.variants.keys.drop(1).intersect?(triggers) }
      end

      def render_events(train, schedules, name_trigger)
        train.variants.keys.flat_map do |trigger|
          prefix = name_trigger && train.variants.size > 1 ? "#{trigger} " : ''
          schedules.select { |_verb, schedule| schedule.key?(trigger) }.map do |verb, schedule|
            h('div.left', "#{prefix}#{verb} #{schedule[trigger].join(', ')}")
          end
        end
      end

      def render
        title_props = {
          style: {
            padding: '0.4rem',
            backgroundColor: color_for(:bg2),
            color: color_for(:font2),
            fontStyle: 'italic',
          },
        }
        body_props = {
          style: {
            margin: '0.3rem 0 0.4rem',
            display: 'grid',
            justifyItems: 'center',
          },
        }

        rust_schedule, obsolete_schedule = rust_obsolete_schedule
        schedules = { 'obsoletes' => obsolete_schedule, 'rusts' => rust_schedule }
        name_trigger = rusts_by_variant?(schedules)
        trs = if @game.depot.upcoming.empty?
                'No Upcoming Trains'
              else
                @game.depot.upcoming.reject(&:reserved).group_by(&:name).map do |_name, trains|
                  events = render_events(trains.first, schedules, name_trigger)

                  count_str = trains.first.unlimited ? 'Unlimited' : "×#{trains.size}"

                  tds = [h(:td, @game.info_train_name(trains.first)),
                         h("td#{price_str_class}", @game.info_train_price(trains.first)),
                         h('td.right', count_str)]
                  tds << h('td.right', events) unless events.empty?

                  h(:tr, tds)
                end
              end

        h('div#upcoming_trains.card', [
          h('div.title', title_props, 'Upcoming Trains'),
          h(:div, body_props, [
            h(:table, [h(:tbody, trs)]),
          ]),
        ])
      end
    end
  end
end
