class Snippet < ApplicationRecord
  SEGMENT_FORMAT = /\A[a-z0-9_-]+\z/
  VISIBILITIES = %w[public private].freeze

  belongs_to :user, optional: true

  validates :slug, presence: true, uniqueness: true, format: { with: SEGMENT_FORMAT }
  validates :group_name, format: { with: SEGMENT_FORMAT }, allow_blank: true
  validates :project_name, format: { with: SEGMENT_FORMAT }, allow_blank: true
  validates :project_name, uniqueness: { scope: :group_name }, if: -> { group_name.present? && project_name.present? }
  validates :visibility, inclusion: { in: VISIBILITIES }
  validates :source, presence: true
  validate :source_must_parse

  before_validation :normalize_names

  scope :visible_to, ->(viewer) {
    if viewer
      where("visibility = 'public' OR user_id = ?", viewer.id)
    else
      where(visibility: "public")
    end
  }

  def private?
    visibility == "private"
  end

  def viewable_by?(viewer)
    !private? || (viewer.present? && user_id == viewer.id)
  end

  def editable_by?(editor)
    editor.present? && (user_id.nil? || user_id == editor.id)
  end

  def parsed_parts
    @parsed_parts ||= Snippetion::Parser.parse(source)
  end

  def optional_parts
    parsed_parts.reject(&:required)
  end

  def render(choice = "0")
    Snippetion::Parser.render_parts(parsed_parts, choice)
  end

  def display_title
    title.presence || (group_name.present? && project_name.present? ? "#{group_name}/#{project_name}" : slug)
  end

  private

  def normalize_names
    self.slug = slug.to_s.strip.downcase
    self.group_name = group_name.presence&.strip&.downcase
    self.project_name = project_name.presence&.strip&.downcase
    self.source = source.gsub(/\r\n?/, "\n") if source.present?
  end

  def source_must_parse
    return if source.blank?

    @parsed_parts = Snippetion::Parser.parse(source)
  rescue Snippetion::ParseError => e
    errors.add(:source, e.message)
  end
end
