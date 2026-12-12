# frozen_string_literal: true

module View
  module Game
    module TitleView
      def title_view(name)
        title_module = @game.class.name.split('::')[-2]
        View::Game.const_get(title_module, false).const_get(name, false)
      end
    end
  end
end
