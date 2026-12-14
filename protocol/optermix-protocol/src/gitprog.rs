//! SEC-13 (#105, open item 27(h)): the programs a repository's git config makes git run, as
//! paths, so that Git refuses to run them from a folder a client can write and Files refuses to
//! replace them (owner decision 2026-12-15, "Git safe mode").
//!
//! A config may name a program by a path in the work tree (`filter.x.clean = sh tools/clean.sh`,
//! `core.hooksPath = githooks`); a client that can write that path through Files could then make
//! the next status, diff or commit run what it wrote. This module reads only the configuration
//! values (the caller gets them from `git config --get-regexp` [`PROGRAM_KEYS`], which runs
//! nothing); nothing here runs a program.

use std::path::{Path, PathBuf};

/// The keys whose value names a program (or, for `core.hookspath`, a folder of programs), as a
/// regular expression for `git config --null --get-regexp` (keys come back lowercased).
pub const PROGRAM_KEYS: &str = r"^(filter\..*\.(clean|smudge|process)|diff\..*\.(textconv|command)|merge\..*\.driver|gpg\.(.*\.)?program|core\.(fsmonitor|hookspath|sshcommand|editor)|sequence\.editor)$";

/// The refusal Git gives for such a repository (shown in the apps).
pub const REFUSED: &str = "this repository's git settings run a program from a folder that can be changed from the Hub, so Git is off here (open item 27(h)); change those settings on the machine itself";

/// The words of a command value as git hands it to the shell, quotes removed. Good enough to find
/// path-like words: a word with a quote or escape it cannot split is kept whole (more is kept,
/// never less).
fn words(value: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let mut quote: Option<char> = None;
    let mut chars = value.chars().peekable();
    while let Some(c) = chars.next() {
        match (quote, c) {
            (Some(q), c) if c == q => quote = None,
            (None, '\'' | '"') => quote = Some(c),
            (None, '\\') => {
                if let Some(n) = chars.next() {
                    cur.push(n);
                }
            }
            (None, c) if c.is_whitespace() || matches!(c, ';' | '&' | '|' | '(' | ')' | '<' | '>' | '`') => {
                if !cur.is_empty() {
                    out.push(std::mem::take(&mut cur));
                }
            }
            (_, c) => cur.push(c),
        }
    }
    if !cur.is_empty() {
        out.push(cur);
    }
    out
}

/// The paths the program-valued entries name: for `core.hookspath` the value itself (a folder),
/// for the others every word with a path separator (`sh tools/clean.sh` names `tools/clean.sh`; a
/// bare `git-lfs` is looked up on PATH, not in the work tree). Relative paths are joined to
/// `work_tree` (git runs filters and drivers there); `~/` to `home`. `core.fsmonitor` set to a
/// boolean names nothing. Duplicates are left out.
pub fn named_programs(entries: &[(String, String)], work_tree: &Path, home: Option<&Path>) -> Vec<PathBuf> {
    let mut out: Vec<PathBuf> = Vec::new();
    let mut add = |p: &str| {
        let p = p.trim();
        if p.is_empty() {
            return;
        }
        let path = if let Some(rest) = p.strip_prefix("~/") {
            match home {
                Some(h) => h.join(rest),
                None => return,
            }
        } else if Path::new(p).is_absolute() {
            PathBuf::from(p)
        } else {
            work_tree.join(p)
        };
        if !out.contains(&path) {
            out.push(path);
        }
    };
    for (key, value) in entries {
        let key = key.to_ascii_lowercase();
        if key == "core.hookspath" {
            add(value);
            continue;
        }
        if key == "core.fsmonitor" && matches!(value.trim().to_ascii_lowercase().as_str(), "" | "true" | "false" | "yes" | "no" | "on" | "off" | "1" | "0") {
            continue;
        }
        for w in words(value) {
            let w = w.split_once('=').map_or(w.as_str(), |(_, v)| v);
            if w.contains('/') || w.contains('\\') {
                add(w);
            }
        }
    }
    out
}

/// Whether `p` is `dir` or below it (lexically; the caller passes canonical paths where it can).
pub fn within(p: &Path, dir: &Path) -> bool {
    p.starts_with(dir)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn e(k: &str, v: &str) -> (String, String) {
        (k.to_owned(), v.to_owned())
    }

    #[test]
    fn the_27h_proof_of_concept_names_its_work_tree_script() {
        let wt = Path::new("/repo");
        let got = named_programs(&[e("filter.x.clean", "sh tools/clean.sh"), e("filter.x.smudge", "cat")], wt, None);
        assert_eq!(got, vec![PathBuf::from("/repo/tools/clean.sh")]);
    }

    #[test]
    fn program_keys_quotes_hooks_home_and_bare_commands() {
        let wt = Path::new("/repo");
        let home = Path::new("/home/p");
        let got = named_programs(
            &[
                e("core.hookspath", "githooks"),
                e("diff.img.textconv", "\"./bin/show image\" --flag"),
                e("filter.lfs.process", "git-lfs filter-process"),
                e("gpg.program", "~/bin/gpg-wrap"),
                e("merge.ours.driver", "/usr/bin/true %O %A %B"),
                e("core.fsmonitor", "true"),
                e("core.fsmonitor", "scripts/watch"),
                e("core.sshcommand", "ssh -i keys/id"),
            ],
            wt,
            Some(home),
        );
        assert_eq!(
            got,
            vec![
                PathBuf::from("/repo/githooks"),
                PathBuf::from("/repo/./bin/show image"),
                PathBuf::from("/home/p/bin/gpg-wrap"),
                PathBuf::from("/usr/bin/true"),
                PathBuf::from("/repo/scripts/watch"),
                PathBuf::from("/repo/keys/id"),
            ]
        );
    }

    #[test]
    fn shell_operators_split_words_and_assignments_keep_their_path() {
        let got = named_programs(&[e("filter.x.clean", "A=lib/env.sh;tools/a.sh|tools/b.sh")], Path::new("/r"), None);
        assert_eq!(got, vec![PathBuf::from("/r/lib/env.sh"), PathBuf::from("/r/tools/a.sh"), PathBuf::from("/r/tools/b.sh")]);
    }
}
