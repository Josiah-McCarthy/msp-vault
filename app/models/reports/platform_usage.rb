module Reports
  # INTERNAL ONLY. Used by the platform team for billing. Spans every MSP.
  class PlatformUsage < Base
    def records
      Credential.all
    end

    def rows
      Account.all.map do |account|
        { account: account.name, users: account.users.count, credentials: account.credentials.count }
      end
    end
  end
end
