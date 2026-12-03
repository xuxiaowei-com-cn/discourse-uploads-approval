# frozen_string_literal: true

module ::DiscourseUploadsApproval
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseUploadsApproval
    config.autoload_paths << File.join(config.root, "lib")
  end
end
