# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe 'the L to 2 upgrade price in the 1822 family' do
    {
      '1822' => [80, 80],
      '1822Africa' => [70, 70],
      '1822CA' => [80, 80],
      '1822CA ERS' => [80, 70],
      '1822CA WRS' => [80, 70],
      '1822MRS' => [80, 70],
      '1822MX' => [80, 80],
      '1822NRS' => [80, 70],
      '1822PNW' => [80, 80],
      '1822PNW Short Scenario' => [80, 70],
      '1822PNW SRS' => [80, 70],
    }.each do |title, (phase_1, phase_2)|
      it "#{title} charges #{phase_1} in phase 1 and #{phase_2} from phase 2" do
        game = Engine.game_by_title(title).new(%w[a b c], seed: 1)
        corporation = game.corporations.find { |c| c.type == :major }
        train = game.depot.upcoming.find { |t| t.name == 'L' }
        game.buy_train(corporation, train, :free)

        expect(game.discountable_trains_for(corporation)).to eq([[train, train, '2', phase_1]])

        until game.phase.upcoming.nil?
          game.phase.next!
          expect(game.discountable_trains_for(corporation)).to eq([[train, train, '2', phase_2]])
        end
      end
    end
  end
end
