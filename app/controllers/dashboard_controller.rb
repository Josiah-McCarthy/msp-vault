class DashboardController < ApplicationController
  def show
    @stats = Rails.cache.fetch(["dashboard/stats", current_account.id], expires_in: 10.minutes) do
      {
        account: current_account.name,
        companies: current_account.companies.count,
        credentials: current_account.credentials.count,
        recently_changed: current_account.credentials.order(updated_at: :desc).limit(5).pluck(:name)
      }
    end
  end
end
