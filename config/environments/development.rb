require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = true
  config.eager_load = false
  config.consider_all_requests_local = true
  config.server_timing = true

  config.cache_store = :memory_store
  config.action_controller.perform_caching = true

  config.active_record.migration_error = :page_load
  config.active_record.verbose_query_logs = true
  config.log_level = :debug

  # Codespaces serves the app on a *.app.github.dev host through a proxy.
  config.hosts.clear
  config.action_controller.forgery_protection_origin_check = false
end
