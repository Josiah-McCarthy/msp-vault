require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

module MspVault
  class Application < Rails::Application
    config.load_defaults 8.0

    # Jobs run inline so the lab has no queue to manage.
    config.active_job.queue_adapter = :inline

    config.generators do |g|
      g.test_framework :rspec
      g.system_tests nil
    end
  end
end
