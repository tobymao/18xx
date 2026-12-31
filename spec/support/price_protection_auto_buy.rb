# frozen_string_literal: true

RSpec.shared_examples 'auto buy during price protection' do |fixture:, action:, president:, corporation:|
  define_method(:open_price_protection) do |unconditional:|
    game = fixture_at_action(action - 1, clear_cache: true)
    player = game.players.find { |p| p.name == president }
    target = game.corporation_by_id(corporation)
    program = Engine::Action::ProgramBuyShares.new(
      player,
      corporation: target,
      until_condition: player.num_shares_of(target) + 1,
      sources: %i[ipo market],
      unconditional: unconditional
    )
    game.process_action(program).maybe_raise!

    trigger = JSON.parse(File.read("public/fixtures/#{fixture}.json"))['actions'].find { |a| a['id'] == action }
    game.process_action(trigger, add_auto_actions: true).maybe_raise!
    expect(game.round.active_step).to be_a(Engine::Game::G1870::Step::PriceProtection)
    expect(game.current_entity).to eq(player)
    [game, player, program]
  end

  it 'stays on when unconditional, leaving the price protection to the player' do
    game, player, program = open_price_protection(unconditional: true)

    expect(game.actions.last.auto_actions).to be_empty
    expect(game.programmed_actions[player]).to eq([program])
  end

  it 'turns off when conditional' do
    game, player, = open_price_protection(unconditional: false)

    expect(game.actions.last.auto_actions.map(&:type)).to eq(['program_disable'])
    expect(game.programmed_actions[player]).to be_empty
  end
end
