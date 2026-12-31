# frozen_string_literal: true

require 'spec_helper'
require 'lib/settings'
require 'view/create_game'

describe View::CreateGame do
  let(:component) do
    described_class.new(nil, selected_game: Engine.meta_by_title('1889'), mode: mode,
                             min_p: { '1889' => 2 }, max_p: { '1889' => 4 })
  end
  let(:params) { { title: '1889', min_players: '2', max_players: '2', player_1: 'A', player_2: 'B' } }

  %i[multi hotseat].each do |submit_mode|
    context "in #{submit_mode} mode" do
      let(:mode) { submit_mode }
      let(:create) { mode == :multi ? :create_game : :create_hotseat }

      { '2233' => 2233, '0' => 0, ' 12 ' => 12, '' => nil }.each do |input, expected|
        it "submits seed #{input.inspect} as #{expected.inspect}" do
          allow(component).to receive(:params).and_return(params.merge(seed: input))
          expect(component).to receive(create) do |*args, **kwargs|
            submitted_seed = mode == :multi ? args.first[:seed] : kwargs.dig(:settings, :seed)
            expect(submitted_seed).to eq(expected)
          end
          component.submit
        end
      end

      it 'rejects a nonnumeric seed' do
        allow(component).to receive(:params).and_return(params.merge(seed: 'seed!'))
        expect(component).to receive(:store).with(:flash_opts, 'Random seed must be an integer.')
        expect(component).not_to receive(create)
        component.submit
      end
    end
  end
end
