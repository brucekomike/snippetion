namespace :snippetion do
  desc "Import *.snippet files from projects/<group>/<project>.snippet into SQLite"
  task import: :environment do
    root = Rails.root.join("projects")
    unless root.directory?
      puts "No projects directory at #{root}"
      next
    end

    Dir.glob(root.join("*/*.snippet")).sort.each do |path|
      rel = Pathname.new(path).relative_path_from(root)
      group_name = rel.dirname.to_s
      project_name = rel.basename(".snippet").to_s
      slug = "#{group_name}-#{project_name}"
      source = File.read(path)

      snippet = Snippet.find_by(group_name: group_name, project_name: project_name) ||
                Snippet.find_by(slug: slug) ||
                Snippet.new(slug: slug, group_name: group_name, project_name: project_name)
      snippet.source = source
      snippet.title ||= "#{group_name}/#{project_name}"
      snippet.save!
      puts "Imported #{group_name}/#{project_name} as /s/#{snippet.slug}"
    end
  end
end
