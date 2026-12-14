require "csv"

# Writes a CSV of credentials for an MSP and returns the file path.
class ExportJob < ApplicationJob
  def perform(credential_ids, account_id)
    credentials = Credential.where(id: credential_ids)

    dir = Rails.root.join("public", "exports")
    FileUtils.mkdir_p(dir)
    path = dir.join("account-#{account_id}-#{Date.current}.csv")

    CSV.open(path, "w") do |csv|
      csv << %w[name username secret url]
      credentials.each { |c| csv << [c.name, c.username, c.secret, c.url] }
    end

    path.to_s
  end
end
