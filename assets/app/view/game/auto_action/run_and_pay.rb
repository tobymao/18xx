# frozen_string_literal: true

require 'lib/settings'
require 'view/game/auto_action/base'

module View
  module Game
    module AutoAction
      class RunAndPay < Base
        include Lib::Settings

        LOGO_STYLE = { height: '1.5rem', verticalAlign: 'middle', marginRight: '0.5rem' }.freeze

        def render
          children = [
            h(:h3, 'Auto Run and Pay Out'),
            h(:p, 'Each operating turn, repeat the previous run, pay out in full and skip every other step. '\
                  'Steps that cannot be skipped (e.g. a forced train purchase) are left to you. '\
                  'Deactivates if the previous run can no longer be repeated (e.g. a train is lost or a route '\
                  'is blocked).'),
          ]

          corporations = @game.corporations.select { |corporation| corporation.owner == @sender }
          if corporations.empty?
            children << h('p.italic', 'You are not the president of any corporation.')
          else
            children.concat(corporations.map { |corporation| render_corporation(corporation) })
          end
          children
        end

        def render_corporation(corporation)
          program = program_for(corporation)
          form = {}

          title = [
            h(:img, { attrs: { src: logo(corporation) }, style: LOGO_STYLE }),
            corporation.full_name,
          ]
          title << " (Enabled #{program.until_description})" if program

          buttons = [render_button(program ? 'Update' : 'Enable') { enable(corporation, form) }]
          buttons << render_button('Disable') { disable_corporation(corporation) } if program

          h(:div, { style: { marginBottom: '1rem' } }, [
            h(:h4, title),
            *until_conditions.map { |until_condition| render_until_radio(corporation, form, until_condition, program) },
            h(:div, buttons),
          ])
        end

        def until_conditions
          Engine::Action::ProgramRunAndPay::UNTIL_CONDITIONS
        end

        def until_label(until_condition)
          case until_condition
          when 'turn' then 'Next operating turn'
          when 'phase' then 'Until next phase change'
          else 'Until the end of the game'
          end
        end

        def render_until_radio(corporation, form, until_condition, program)
          render_input(
            until_label(until_condition),
            id: radio_id(corporation, until_condition),
            type: 'radio',
            inputs: form,
            attrs: {
              name: "run_and_pay_until_#{corporation.id}",
              checked: (program&.until_condition || 'phase') == until_condition,
            },
          )
        end

        def radio_id(corporation, until_condition)
          "run_and_pay_#{corporation.id}_#{until_condition}"
        end

        def program_for(corporation)
          @settings.find { |program| program.corporation == corporation }
        end

        def logo(corporation)
          setting_for(:simple_logos, @game) ? corporation.simple_logo : corporation.logo
        end

        def enable(corporation, form)
          selected = params(form)
          until_condition = until_conditions.find { |condition| selected[radio_id(corporation, condition)] }
          program = Engine::Action::ProgramRunAndPay.new(
            @sender,
            corporation: corporation,
            until_condition: until_condition,
            phase: @game.phase.name,
            last_operated: corporation.last_operated,
          )
          enable_program = -> { process_action(program) }

          idle_trains = corporation.trains - corporation.last_run_trains
          return enable_program.call if idle_trains.empty?

          opts = {
            color: :yellow,
            click: enable_program,
            message: idle_trains_warning(corporation, idle_trains),
          }
          store(:confirm_opts, opts, skip: false)
        end

        def idle_trains_warning(corporation, idle_trains)
          train_names = idle_trains.map(&:name).join(', ')
          "#{corporation.name} has trains that were not in its last run (#{train_names}). "\
            'They will not run while Auto Run and Pay Out is on.'
        end

        def disable_corporation(corporation)
          process_action(
            Engine::Action::ProgramDisable.new(
              @sender,
              reason: 'user',
              original_type: 'program_run_and_pay',
              corporation: corporation,
            )
          )
        end
      end
    end
  end
end
