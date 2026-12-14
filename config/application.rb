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

    # PT-2026-021: Active Record Encryption keys come from the environment,
    # never the repo. Generate with `bin/rails db:encryption:init`.
    config.active_record.encryption.primary_key          = ENV["AR_ENCRYPTION_PRIMARY_KEY"]
    config.active_record.encryption.deterministic_key    = ENV["AR_ENCRYPTION_DETERMINISTIC_KEY"]
    config.active_record.encryption.key_derivation_salt  = ENV["AR_ENCRYPTION_KEY_DERIVATION_SALT"]
    # Lets the data migration read pre-encryption rows while it re-encrypts them.
    config.active_record.encryption.support_unencrypted_data = true

    config.generators do |g|
      g.test_framework :rspec
      g.system_tests nil
    end
  end
end
