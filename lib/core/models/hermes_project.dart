/// Hermes Project records exposed by the Gateway `projects.*` JSON-RPC family.
///
/// These mirror `hermes_cli/projects_db.py` (`Project.to_dict` and
/// `ProjectFolder.to_dict`) so Android reads the same server-owned workspace
/// Hermes Desktop reads, instead of a client-only organization store.
library;

import 'project_json_helpers.dart';

/// One workspace folder attached to a [HermesProject].
class ProjectFolder {
  final String path;
  final String? label;
  final bool isPrimary;
  final int? addedAt;

  const ProjectFolder({
    required this.path,
    this.label,
    this.isPrimary = false,
    this.addedAt,
  });

  factory ProjectFolder.fromJson(Map<String, dynamic> json) {
    final path = jsonTrimmedString(json['path']);
    if (path == null) {
      throw const FormatException('A project folder requires a path');
    }
    return ProjectFolder(
      path: path,
      label: jsonTrimmedString(json['label']),
      isPrimary: json['is_primary'] == true,
      addedAt: jsonInt(json['added_at']),
    );
  }
}

/// A server-owned Hermes Project: a named, multi-folder workspace.
class HermesProject {
  final String id;
  final String slug;
  final String name;
  final String? description;
  final String? icon;
  final String? color;
  final String? boardSlug;
  final String? primaryPath;
  final bool archived;
  final int? createdAt;
  final List<ProjectFolder> folders;

  const HermesProject({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    this.icon,
    this.color,
    this.boardSlug,
    this.primaryPath,
    this.archived = false,
    this.createdAt,
    this.folders = const [],
  });

  factory HermesProject.fromJson(Map<String, dynamic> json) {
    final id = jsonTrimmedString(json['id']);
    if (id == null) {
      throw const FormatException('A project record requires an id');
    }
    final name = jsonTrimmedString(json['name']) ?? id;
    final rawFolders = json['folders'];
    return HermesProject(
      id: id,
      slug: jsonTrimmedString(json['slug']) ?? id,
      name: name,
      description: jsonTrimmedString(json['description']),
      icon: jsonTrimmedString(json['icon']),
      color: jsonTrimmedString(json['color']),
      boardSlug: jsonTrimmedString(json['board_slug']),
      primaryPath: jsonTrimmedString(json['primary_path']),
      archived: json['archived'] == true,
      createdAt: jsonInt(json['created_at']),
      folders: rawFolders is List
          ? rawFolders
                .whereType<Map>()
                .map(
                  (folder) =>
                      ProjectFolder.fromJson(Map<String, dynamic>.from(folder)),
                )
                .toList(growable: false)
          : const [],
    );
  }

  /// Ephemeral selection for a new chat, never a project-record update.
  HermesProject inLane(String path) =>
      HermesProject(id: id, slug: slug, name: name, primaryPath: path);

  /// The folder Hermes treats as this project's working directory, when known.
  String? get workingDirectory {
    if (primaryPath != null) return primaryPath;
    for (final folder in folders) {
      if (folder.isPrimary) return folder.path;
    }
    return folders.isEmpty ? null : folders.first.path;
  }
}

/// The full `projects.list` payload: every project plus the selected one.
class ProjectsSnapshot {
  final List<HermesProject> projects;

  /// The gateway's active project, or `null` when nothing is selected or the
  /// reported id no longer resolves to a known project.
  final String? activeId;

  const ProjectsSnapshot({required this.projects, this.activeId});

  factory ProjectsSnapshot.fromJson(Map<String, dynamic> json) {
    final rawProjects = json['projects'];
    final projects = rawProjects is List
        ? rawProjects
              .whereType<Map>()
              .map(
                (project) =>
                    HermesProject.fromJson(Map<String, dynamic>.from(project)),
              )
              .toList(growable: false)
        : const <HermesProject>[];
    final rawActiveId = jsonTrimmedString(json['active_id']);
    final activeId = projects.any((project) => project.id == rawActiveId)
        ? rawActiveId
        : null;
    return ProjectsSnapshot(projects: projects, activeId: activeId);
  }

  static const empty = ProjectsSnapshot(projects: []);

  List<HermesProject> get active =>
      projects.where((project) => !project.archived).toList(growable: false);

  List<HermesProject> get archived =>
      projects.where((project) => project.archived).toList(growable: false);

  HermesProject? get activeProject {
    final id = activeId;
    if (id == null) return null;
    for (final project in projects) {
      if (project.id == id) return project;
    }
    return null;
  }
}
