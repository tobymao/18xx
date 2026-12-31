# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1841::Game do
  def load_before_action(name, action_id)
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1841', "#{name}.json")))
    actions = data['actions']
    index = actions.index { |action| action['id'] == action_id }
    [Engine::Game.load(data.merge('actions' => actions[0...index]), strict: true), actions[index]]
  end

  def process(game, action)
    result = game.process_action(action, add_auto_actions: true)
    result.maybe_raise!
  end

  def move_to_pool(game, share, allow_president_change: false)
    game.share_pool.transfer_shares(share.to_bundle, game.share_pool,
                                    allow_president_change: allow_president_change)
  end

  def setup_offboards_merger
    game, merge = load_before_action('1841_game_end_offboards', 496)
    player = game.corporation_by_id('CGTF').owner
    corpa = game.corporation_by_id('CGTF')
    corpb = game.corporation_by_id('ATFA')
    player.shares_of(corpa).reject(&:president).each { |share| move_to_pool(game, share) }
    player.shares_of(corpb).dup.each { |share| move_to_pool(game, share) }
    [game, merge, player]
  end

  def choose(game, entity, choice)
    process(game, Engine::Action::Choose.new(entity, choice: choice))
  end

  it 'offers the unclaimed presidency to a corporation holding 30%' do
    game, merge, player = setup_offboards_merger
    sftg = game.corporation_by_id('SFTG')
    target = game.corporation_by_id('CTDA')
    cash = sftg.cash

    process(game, merge)
    step = game.round.active_step
    expect(step.pending_option[:entity]).to eq(player)
    choose(game, player, :no)

    expect(step.pending_option[:entity]).to eq(sftg)
    expect(step.choices.keys).to contain_exactly(:pres, :no)
    expect(step.choice_name).to include('owned by SFTG')
    expect(step.choices[:pres]).to include(game.format_currency(game.pres_upgrade_cost(30, target)))
    choose(game, sftg, :pres)

    expect(sftg.cash).to eq(cash - game.pres_upgrade_cost(30, target))
    expect(target.owner).to eq(sftg)
    expect(game.controller(target)).to eq(player)
    expect(game.frozen?(target)).to be(false)
  end

  it 'offers the unclaimed presidency to a corporation with an odd 10% share' do
    game, merge = load_before_action('132002', 650)
    player = game.players.find { |p| p.name == 'Player 3' }
    afi = game.corporation_by_id('AFI')
    target = game.corporation_by_id('ICSF')
    cash = afi.cash

    process(game, merge)
    choose(game, player, :no)
    choose(game, player, :cash)

    step = game.round.active_step
    expect(step.pending_option[:entity]).to eq(afi)
    expect(step.choices.keys).to include(:pres)
    expect(step.choice_name).to include('owned by AFI')
    expect(step.choices[:pres]).to include(game.format_currency(game.pres_upgrade_cost(10, target)))
    choose(game, afi, :pres)

    expect(afi.cash).to eq(cash - game.pres_upgrade_cost(10, target))
    expect(target.owner).to eq(afi)
    expect(game.controller(target)).to eq(afi.player)
    expect(game.frozen?(target)).to be(false)
  end

  it 'does not offer the presidency to a frozen corporation' do
    game, merge, player = setup_offboards_merger
    sftg = game.corporation_by_id('SFTG')
    player.shares_of(sftg).reject(&:president).each do |share|
      move_to_pool(game, share, allow_president_change: true)
    end
    player.shares_of(sftg).select(&:president).each do |share|
      move_to_pool(game, share, allow_president_change: true)
    end
    game.update_frozen!
    expect(game.frozen?(sftg)).to be(true)

    process(game, merge)
    step = game.round.active_step
    expect(step.pending_option[:entity]).to eq(player)
    expect { choose(game, player, :no) }
      .to raise_error(Engine::GameError, /Cannot complete this merger without a president/)
  end
end
