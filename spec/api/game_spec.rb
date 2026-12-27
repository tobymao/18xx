# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/game/<game_id>', :api do
  let(:owner) { create_user('api_spec_owner') }
  let(:player) { create_user('api_spec_player') }
  let(:game) { create_game(owner, players: [owner, player], **params) }
  let(:params) { {} }

  def post_to_game(route, user: owner, **body)
    post_as(user, "/api/game/#{game.id}/#{route}", **body)
  end

  context 'when the game is new' do
    it 'lets the owner start it' do
      status, = post_to_game('start')

      expect(status).to eq(200)
      expect(game.reload.status).to eq('active')
      expect(game.acting).not_to be_empty
    end

    it 'lets the owner kick a player' do
      status, = post_to_game('kick', id: player.id)

      expect(status).to eq(200)
      expect(player_ids(game)).to eq([owner.id])
    end

    it 'lets the owner set the player order' do
      order = [player.id, owner.id]
      status, body = post_to_game('player_order', player_order: order)

      expect(status).to eq(200)
      expect(body['players'].map { |p| p['id'] }).to eq(order)
    end

    it 'lets the owner delete it' do
      status, body = post_to_game('delete')

      expect(status).to eq(200)
      expect(body['deleted']).to be(true)
      expect(Game[game.id]).to be_nil
    end

    {
      'Game Full' => { min_players: 2, max_players: 3 },
      'Minimum player count reached' => { min_players: 3, max_players: 4 },
      nil => { min_players: 2, max_players: 4 },
    }.each do |type, limits|
      context "with #{limits}" do
        let(:params) { limits }

        it "lets a third player join and sends the owner #{type || 'nothing'}" do
          joiner = create_user('api_spec_joiner')
          allow(MessageBus).to receive(:publish)
          status, = post_to_game('join', user: joiner)

          expect(status).to eq(200)
          expect(player_ids(game)).to contain_exactly(owner.id, player.id, joiner.id)
          if type
            expect(MessageBus).to have_received(:publish).once.with('/turn', hash_including(type: type, user_ids: [owner.id]))
          else
            expect(MessageBus).not_to have_received(:publish)
          end
        end
      end
    end

    it 'refuses a player who does not own it' do
      status, = post_to_game('delete', user: player)

      expect(status).to eq(401)
      expect(Game[game.id]).not_to be_nil
    end
  end

  {
    'active' => {},
    'finished' => { finished_at: Time.at(0) },
    'archived' => { finished_at: Time.at(0) },
  }.each do |game_status, extra|
    context "when the game is #{game_status}" do
      let(:params) { { status: game_status, round: 'Operating Round', turn: 3, acting: [player.id], **extra } }

      {
        'start' => ->(_) { {} },
        'kick' => ->(ids) { { id: ids.last } },
        'player_order' => ->(ids) { { player_order: ids.reverse } },
        'delete' => ->(_) { {} },
      }.each do |route, body|
        it "refuses #{route} and leaves the game unchanged" do
          before = game.reload.values.dup
          ids = player_ids(game)
          status, response = post_to_game(route, **body.call(ids))

          expect(status).to eq(400)
          expect(response['error']).to eq('Game has already started')
          expect(Game[game.id]&.values).to eq(before)
          expect(player_ids(game)).to eq(ids)
        end
      end
    end
  end
end
