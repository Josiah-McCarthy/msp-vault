module Reports
  # Customer-facing: credentials not rotated in 90 days.
  class CredentialAge < Base
    def rows
      records.where(updated_at: ..90.days.ago).pluck(:name, :updated_at).map do |name, at|
        { name: name, last_rotated: at.to_date }
      end
    end
  end
end
