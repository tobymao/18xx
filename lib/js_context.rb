# frozen_string_literal: true

require 'mini_racer'
require 'opal'

class JsContext
  def initialize(file)
    @file = file
    opal_runtime = Opal::Builder.build('opal').to_s
    file_contents = File.read(@file, encoding: 'UTF-8')
    @source = "#{opal_runtime}\n#{file_contents}"
  end

  def eval(script)
    context = MiniRacer::Context.new
    context.eval(@source, filename: @file)
    context.eval(script, filename: @file)
  ensure
    context&.dispose
  end
end
