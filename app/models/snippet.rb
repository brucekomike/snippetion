class Snippet < ApplicationRecord
  SEGMENT_FORMAT = /\A[a-z0-9_-]+\z/

  validates :slug, presence: true, uniqueness: true, format: { with: SEGMENT_FORMAT }
  validates :group_name, format: { with: SEGMENT_FORMAT }, allow_blank: true
  validates :project_name, format: { with: SEGMENT_FORMAT }, allow_blank: true
  validates :project_name, uniqueness: { scope: :group_name }, if: -> { group_name.present? && project_name.present? }
  validates :source, presence: true
  validate :source_must_parse

  before_validation :normalize_names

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
  end

  def source_must_parse
    return if source.blank?

    @parsed_parts = Snippetion::Parser.parse(source)
  rescue Snippetion::ParseError => e
    errors.add(:source, e.message)
  end
end
