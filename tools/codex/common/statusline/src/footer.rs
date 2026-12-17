use serde_json::{Value, json};
use std::{
    fs,
    path::Path,
    process::Command,
    time::{SystemTime, UNIX_EPOCH},
};

fn field(color: &str, text: impl AsRef<str>) -> Value {
    json!({"type":"text","props":{"color":color},"children":[text.as_ref()]})
}

fn row(fields: Vec<Value>) -> Value {
    json!({"type":"row","props":{"gap":2,"wrap":"wrap","rowGap":0},"children":fields})
}

fn workspace(cwd: &Path, fields: &mut Vec<Value>) {
    let root = cwd
        .ancestors()
        .find(|p| p.join(".git").exists())
        .unwrap_or(cwd);
    fields.push(field(
        "status-path",
        root.file_name()
            .unwrap_or(root.as_os_str())
            .to_string_lossy(),
    ));
    let git = root.join(".git");
    // Linked worktrees have a gitfile. Let Git resolve it and the per-worktree HEAD.
    let head = if git.is_file() {
        Command::new("git")
            .args(["symbolic-ref", "--quiet", "HEAD"])
            .current_dir(root)
            .output()
            .ok()
            .filter(|o| o.status.success())
            .and_then(|o| String::from_utf8(o.stdout).ok())
    } else {
        fs::read_to_string(git.join("HEAD"))
            .ok()
            .map(|s| s.trim_start_matches("ref: ").to_owned())
    };
    if let Some(head) = head {
        let head = head.trim();
        if let Some(branch) = head.strip_prefix("refs/heads/") {
            fields.push(field("status-branch", format!("({branch})")));
        } else if matches!(head.len(), 40 | 64) && head.bytes().all(|b| b.is_ascii_hexdigit()) {
            fields.push(field("status-branch", "(detached)"));
        }
    }
}

fn tokens(count: u64) -> String {
    if count < 1000 {
        return count.to_string();
    }
    let mut value = count as f64 / 1000.0;
    let mut unit = "K";
    for next in ["M", "B", "T", "P", "E"] {
        if value < 999.5 {
            break;
        }
        value /= 1000.0;
        unit = next;
    }
    let digits = if value < 10.0 {
        2
    } else if value < 100.0 {
        1
    } else {
        0
    };
    let number = format!("{value:.digits$}");
    let number = if digits > 0 {
        number.trim_end_matches('0').trim_end_matches('.')
    } else {
        &number
    };
    format!("{number}{unit}")
}

fn remaining(label: &str, used: f64, color: &str, reset: Option<u64>) -> Value {
    let left = (100.0 - used).max(0.0);
    let mut text = format!("{label} {left:.1}% left").replace(".0%", "%");
    if let Some(seconds) = reset {
        text.push_str(&format!(" (resets in {:.1}h)", seconds as f64 / 3600.0));
    }
    field(if left <= 10.0 { "red" } else { color }, text)
}

fn limits(state: &Value, now: u64, fields: &mut Vec<Value>) {
    let Some(limits) = state["account"]["rate_limits"].as_array() else {
        return;
    };
    let Some(codex) = limits.iter().find(|l| l["limit_id"] == "codex") else {
        return;
    };
    for key in ["primary_limit", "secondary_limit"] {
        let window = &codex[key];
        let label = match window["window_minutes"].as_u64() {
            Some(300) => "5h",
            Some(10080) => "week",
            _ => continue,
        };
        let reset = window["resets_at"].as_u64();
        if reset.is_some_and(|time| time <= now) {
            continue;
        }
        if let Some(used) = window["used_percent"].as_f64() {
            fields.push(remaining(
                label,
                used,
                "status-limit",
                reset.map(|t| t - now),
            ));
        }
    }
}

pub fn render(state: &Value) -> Value {
    let thread = &state["thread"];
    let model = &thread["model"];
    let mut fields = Vec::new();
    if let Some(cwd) = thread["workspace"]["cwd"].as_str() {
        workspace(Path::new(cwd), &mut fields);
    }
    let name = model["display_name"]
        .as_str()
        .or_else(|| model["id"].as_str())
        .unwrap_or("Codex");
    let tier = model["service_tier_display_name"]
        .as_str()
        .or_else(|| model["service_tier"].as_str())
        .filter(|tier| {
            !tier.eq_ignore_ascii_case("normal") && !tier.eq_ignore_ascii_case("standard")
        });
    let details = [Some(name), model["reasoning_level"].as_str(), tier]
        .into_iter()
        .flatten()
        .collect::<Vec<_>>();
    fields.push(field("status-model", details.join(" · ")));
    if let Some(agent) = thread["agent"]["state"].as_str().filter(|s| *s != "ready") {
        fields.push(field("status-state", agent));
    }
    let mut rows = vec![row(fields)];
    let usage = &thread["usage"];
    let ctx = &usage["context"];
    let mut budget = Vec::new();
    let counts = ctx["used_tokens"]
        .as_u64()
        .zip(ctx["context_window_size"].as_u64())
        .filter(|&(_, size)| size > 0);
    let pct = ctx["used_percentage"]
        .as_f64()
        .or_else(|| counts.map(|(used, size)| 100.0 * used as f64 / size as f64));
    if let Some(used) = pct {
        budget.push(remaining("ctx", used, "status-usage", None));
    }
    if let Some((used, size)) = counts {
        budget.push(field(
            "status-usage",
            format!("{}/{} tokens", tokens(used), tokens(size)),
        ));
    }
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs();
    limits(state, now, &mut budget);
    if !budget.is_empty() {
        rows.push(row(budget));
    }

    let mut totals = Vec::new();
    for (key, label) in [
        ("total_input_tokens", "in"),
        ("cache_read_input_tokens", "cache read"),
        ("cache_write_input_tokens", "cache write"),
        ("output_tokens", "out"),
    ] {
        if let Some(n) = usage["total"][key].as_u64() {
            totals.push(format!("{label} {}", tokens(n)));
        }
    }
    if !totals.is_empty() {
        rows.push(field(
            "status-metadata",
            format!("Thread tokens · {}", totals.join(" · ")),
        ));
    }
    json!({"type":"col","props":{"gap":0},"children":rows})
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn compact_counts() {
        for (n, expected) in [
            (999, "999"),
            (1000, "1K"),
            (9702, "9.7K"),
            (46220, "46.2K"),
            (107056, "107K"),
            (100000, "100K"),
            (999500, "1M"),
            (1070563, "1.07M"),
        ] {
            assert_eq!(tokens(n), expected);
        }
    }

    #[test]
    fn show_only_nonstandard_speeds() {
        for (tier, display, expected) in [
            ("normal", None, "Codex · medium"),
            ("default", Some("Standard"), "Codex · medium"),
            ("priority", Some("Fast"), "Codex · medium · Fast"),
            ("ultrafast", None, "Codex · medium · ultrafast"),
        ] {
            let state = json!({"thread":{"model":{"reasoning_level":"medium",
                "service_tier":tier,"service_tier_display_name":display}}});
            assert_eq!(
                render(&state)["children"][0]["children"][0],
                field("status-model", expected)
            );
        }
    }

    #[test]
    fn hide_ready_and_version() {
        let mut state =
            json!({"app":{"cli_version":"0.178.0"},"thread":{"agent":{"state":"ready"}}});
        assert_eq!(
            render(&state)["children"][0],
            row(vec![field("status-model", "Codex")])
        );
        state["thread"]["agent"]["state"] = json!("working");
        assert_eq!(
            render(&state)["children"][0]["children"][1],
            field("status-state", "working")
        );
    }

    #[test]
    fn weekly_primary_is_not_five_hours() {
        let state = json!({"account":{"rate_limits":[{"limit_id":"codex",
            "primary_limit":{"window_minutes":10080,"used_percent":53,"resets_at":3761},
            "secondary_limit":null}]}});
        let mut fields = vec![];
        limits(&state, 100, &mut fields);
        assert_eq!(
            fields,
            vec![field("status-limit", "week 47% left (resets in 1.0h)")]
        );
        fields.clear();
        limits(&state, 3761, &mut fields);
        assert!(fields.is_empty());
    }

    #[test]
    fn only_known_windows_and_measured_values() {
        let mut state = json!({"account":{"rate_limits":[{"limit_id":"codex",
            "primary_limit":{"window_minutes":300,"used_percent":0},
            "secondary_limit":{"window_minutes":10080,"used_percent":102}}]}});
        let mut fields = vec![];
        limits(&state, 100, &mut fields);
        assert_eq!(
            fields,
            vec![
                field("status-limit", "5h 100% left"),
                field("red", "week 0% left")
            ]
        );
        state["account"]["rate_limits"][0]["primary_limit"]["window_minutes"] = Value::Null;
        state["account"]["rate_limits"][0]["secondary_limit"]["used_percent"] = Value::Null;
        fields.clear();
        limits(&state, 100, &mut fields);
        assert!(fields.is_empty());
    }

    #[test]
    fn context_and_totals_are_independent() {
        let state = json!({"thread":{"usage":{"context":{"used_tokens":250,"context_window_size":1000},
            "total":{"cache_read_input_tokens":0,"output_tokens":23}}}});
        let rows = &render(&state)["children"];
        assert_eq!(rows[1]["children"][0]["children"][0], "ctx 75% left");
        assert_eq!(
            rows[2]["children"][0],
            "Thread tokens · cache read 0 · out 23"
        );
        assert_eq!(render(&json!({}))["children"].as_array().unwrap().len(), 1);
    }
}
