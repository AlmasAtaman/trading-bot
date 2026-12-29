class User < ApplicationRecord
  has_secure_password

  has_many :accounts, dependent: :restrict_with_error
  has_many :audit_events, dependent: :nullify

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, if: -> { new_record? || !password.nil? }
  validates :full_name, length: { maximum: 120 }
end
