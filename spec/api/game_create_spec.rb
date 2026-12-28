# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/game', :api do
  let(:owner) { create_user('game_create_spec_owner') }
  let(:player) { create_user('game_create_spec_player') }

  def post_game(params)
    post_as(owner, '/api/game', **params)
  end

  def valid_params(**overrides)
    {
      title: '1889',
      description: '',
      min_players: 2,
      max_players: 6,
    }.merge(overrides)
  end

  def expect_created(params, min_players:, max_players:)
    status, body = post_game(params)

    expect(status).to eq(200)
    expect(body['error']).to be_nil
    expect(body['min_players']).to eq(min_players)
    expect(body['max_players']).to eq(max_players)
    game = Game[body['id']]
    expect(game.min_players).to eq(min_players)
    expect(game.max_players).to eq(max_players)
  end

  def expect_refused(params, error: nil)
    count = Game.count
    status, body = post_game(params)

    expect(status).to eq(400)
    expect(body['error']).to be_a(String)
    expect(body['error']).not_to be_empty
    expect(body['error']).to include(error) if error
    expect(Game.count).to eq(count)
  end

  describe 'allowed player counts' do
    it 'accepts the minimum and maximum of the title' do
      expect_created(valid_params, min_players: 2, max_players: 6)
    end

    it 'accepts a range within the title limits' do
      expect_created(valid_params(min_players: 3, max_players: 5), min_players: 3, max_players: 5)
    end

    it 'accepts equal minimum and maximum counts' do
      expect_created(valid_params(min_players: 4, max_players: 4), min_players: 4, max_players: 4)
    end

    it 'accepts numeric strings from the create form' do
      expect_created(valid_params(min_players: '2', max_players: '6'), min_players: 2, max_players: 6)
    end

    it 'accepts optional rule counts within the title range' do
      params = valid_params(title: '18OE', optional_rules: ['extended_full_game'], min_players: 2, max_players: 8)
      expect_created(params, min_players: 2, max_players: 8)
    end

    it 'accepts counts from a game variant' do
      params = valid_params(title: '18OE France-Prussia Scenario', min_players: 2, max_players: 3)
      expect_created(params, min_players: 2, max_players: 3)
    end

    {
      'no variant' => [[], 3, 6],
      'the Kingdom of Romania variant' => [['kingdom_of_romania'], 2, 3],
      'the Transylvania variant' => [['transylvania'], 2, 2],
    }.each do |variant, (rules, min, max)|
      it "accepts 1880 Romania counts for #{variant}" do
        params = valid_params(title: '1880 Romania', optional_rules: rules, min_players: min, max_players: max)
        expect_created(params, min_players: min, max_players: max)
      end
    end

    it 'accepts 1888 counts without the North map' do
      params = valid_params(title: '1888', optional_rules: [], min_players: 2, max_players: 6)
      expect_created(params, min_players: 2, max_players: 6)
    end

    it 'accepts 1888 counts with the North map' do
      params = valid_params(title: '1888', optional_rules: ['north'], min_players: 2, max_players: 6)
      expect_created(params, min_players: 2, max_players: 6)
    end

    it 'accepts a two-player 1825 game with no units selected' do
      params = valid_params(title: '1825', optional_rules: [], min_players: 2, max_players: 2)
      expect_created(params, min_players: 2, max_players: 2)
    end

    it 'accepts a three-player 1825 game with no units selected' do
      params = valid_params(title: '1825', optional_rules: [], min_players: 3, max_players: 3)
      expect_created(params, min_players: 3, max_players: 3)
    end

    it 'accepts counts changed by a 1825 optional rule' do
      params = valid_params(title: '1825', optional_rules: ['unit_123'], min_players: 3, max_players: 9)
      expect_created(params, min_players: 3, max_players: 9)
    end

    it 'accepts a missing optional rules value' do
      expect_created(valid_params(optional_rules: nil), min_players: 2, max_players: 6)
    end

    it 'reads leading-zero counts as decimal numbers' do
      params = valid_params(title: '1825', min_players: '02', max_players: '08')
      expect_created(params, min_players: 2, max_players: 8)
    end

    it 'accepts counts for a title in development' do
      params = valid_params(title: '1812', min_players: 2, max_players: 4)
      expect_created(params, min_players: 2, max_players: 4)
    end
  end

  describe 'refused player counts' do
    {
      'a maximum above the title range' => [{ max_players: 7 }, nil],
      'a minimum below the title range' => [{ min_players: 1 }, nil],
      'a minimum above the maximum' => [{ min_players: 5, max_players: 4 }, nil],
      'a zero minimum' => [{ min_players: 0 }, nil],
      'a zero maximum' => [{ max_players: 0 }, nil],
      'a negative minimum' => [{ min_players: -1 }, nil],
      'a negative maximum' => [{ max_players: -1 }, nil],
      'text as the minimum' => [{ min_players: 'two' }, nil],
      'text as the maximum' => [{ max_players: 'six' }, nil],
      'a hexadecimal minimum' => [{ min_players: '0x2' }, nil],
      'a hexadecimal maximum' => [{ max_players: '0x2' }, nil],
      'a blank minimum' => [{ min_players: '' }, nil],
      'a missing minimum' => [:missing_min, nil],
      'a missing maximum' => [:missing_max, nil],
      'a null minimum' => [{ min_players: nil }, nil],
      'a null maximum' => [{ max_players: nil }, nil],
    }.each do |description, (overrides, error)|
      it "refuses #{description}" do
        params =
          if overrides == :missing_min
            valid_params.except(:min_players)
          elsif overrides == :missing_max
            valid_params.except(:max_players)
          else
            valid_params(**overrides)
          end

        expect_refused(params, error: error)
      end
    end

    {
      'a string' => 'unit_3',
      'an integer' => 5,
      'a boolean' => true,
      'an object' => { a: 1 },
      'an array with an integer' => [1],
      'an array with null' => [nil],
    }.each do |description, optional_rules|
      it "refuses #{description} for optional_rules" do
        expect_refused(valid_params(optional_rules: optional_rules), error: 'optional rules')
      end
    end

    it 'refuses a missing title' do
      expect_refused(valid_params.except(:title), error: 'title')
    end

    it 'refuses an unknown title' do
      expect_refused(valid_params(title: 'Not A Title'), error: 'title')
    end

    it 'refuses counts outside the standard 18OE range' do
      params = valid_params(title: '18OE', min_players: 2, max_players: 8)
      expect_refused(params, error: 'Extended Full Game')
    end

    it 'refuses incompatible optional rules' do
      params = valid_params(title: '18OE', optional_rules: %w[fast_start extended_full_game], min_players: 3, max_players: 8)
      expect_refused(params, error: 'Fast Start')
    end

    it 'refuses counts above a game variant range' do
      params = valid_params(title: '18OE France-Prussia Scenario', min_players: 2, max_players: 4)
      expect_refused(params, error: '3')
    end

    it 'refuses a two-player 1880 Romania game without a variant' do
      params = valid_params(title: '1880 Romania', min_players: 2, max_players: 6)
      expect_refused(params, error: 'Kingdom of Romania')
    end

    it 'refuses counts outside the Transylvania range' do
      params = valid_params(title: '1880 Romania', optional_rules: ['transylvania'], min_players: 2, max_players: 3)
      expect_refused(params, error: 'Transylvania')
    end

    it 'refuses counts above a title in development' do
      params = valid_params(title: '1812', min_players: 2, max_players: 5)
      expect_refused(params, error: '4')
    end
  end

  describe 'all titles' do
    it 'accepts the lowest and highest PLAYER_RANGE counts unless check_options refuses them' do
      Engine::GAME_METAS.each do |meta|
        min, max = meta::PLAYER_RANGE
        [[min, min], [max, max], [min, max]].uniq.each do |min_players, max_players|
          next if meta.check_options([], min_players, max_players)&.[](:error)

          params = {
            title: meta.title,
            description: '',
            min_players: min_players,
            max_players: max_players,
            optional_rules: [],
          }
          status, body = post_game(params)
          expect(status).to eq(200), "#{meta.title} #{min_players}-#{max_players}: #{body['error']}"
        end
      end
    end
  end

  describe 'existing games' do
    it 'still loads an existing game with counts outside the title range' do
      game = create_game(owner, min_players: -1, max_players: 99, players: [owner, player])
      engine = Engine::Game.load(game)

      expect(engine.exception).to be_nil
      expect(engine.players.size).to eq(2)
      expect(game.reload.values.slice(:min_players, :max_players)).to eq(min_players: -1, max_players: 99)
    end

    it 'still joins and starts an existing game with counts outside the title range' do
      game = create_game(owner, min_players: 0, max_players: 100, players: [owner])

      status, = post_as(player, "/api/game/#{game.id}/join")
      expect(status).to eq(200)
      expect(player_ids(game)).to contain_exactly(owner.id, player.id)

      status, = post_as(owner, "/api/game/#{game.id}/start")
      expect(status).to eq(200)
      expect(game.reload.status).to eq('active')
    end

    it 'still loads an existing finished game with counts outside the title range' do
      game = create_game(owner, min_players: 0, max_players: 100, status: 'finished',
                                finished_at: Time.at(0), players: [owner, player])
      engine = Engine::Game.load(game)

      expect(engine.exception).to be_nil
      expect(game.to_h.values_at(:status, :min_players, :max_players)).to eq(['finished', 0, 100])
    end
  end
end
