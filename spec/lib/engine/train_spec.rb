# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Train do
    describe '#clone_unlimited' do
      it 'keeps the subclass and its attributes' do
        train = Game::G18OE::Train.new(name: '7+7', distance: 7, price: 750, level: 7, unlimited: true,
                                       variants: [{ name: '4D', distance: 4, price: 850 }])
        train.variant = '4D'

        clone = train.clone_unlimited

        expect(clone).to be_a(Game::G18OE::Train)
        expect(clone.level).to eq(7)
        expect(clone.name).to eq('7+7')
      end
    end
  end
end
