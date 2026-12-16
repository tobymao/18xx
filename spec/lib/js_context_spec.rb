# frozen_string_literal: true

require 'tempfile'
require_relative '../../lib/js_context'

describe JsContext do
  subject(:js_context) { described_class.new(source.path) }

  let(:source) do
    Tempfile.new(['js_context', '.js']).tap do |file|
      file.write('var answer = function() { return 42; };')
      file.flush
    end
  end
  let(:contexts) { [] }

  before do
    allow(MiniRacer::Context).to receive(:new).and_wrap_original do |original, *args, **kwargs|
      original.call(*args, **kwargs).tap { |context| contexts << context }
    end
  end

  after { source.close! }

  it 'evaluates the script against the file in a context it then disposes' do
    expect(js_context.eval('answer()')).to eq(42)
    expect(contexts.size).to eq(1)
    expect { contexts.first.eval('1') }.to raise_error(MiniRacer::ContextDisposedError)
  end

  it 'disposes the context when the script raises' do
    expect { js_context.eval("throw new Error('boom')") }.to raise_error(MiniRacer::RuntimeError, /boom/)
    expect(contexts.size).to eq(1)
    expect { contexts.first.eval('1') }.to raise_error(MiniRacer::ContextDisposedError)
  end
end
