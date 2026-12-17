use serde_json::{Value, json};
use std::io::{self, BufRead, Write};

mod footer;

const URI: &str = "ui://sid-statusline/footer";

fn respond(method: &str, params: &Value) -> Result<Value, (i32, &'static str)> {
    match method {
        "initialize" => Ok(json!({
            "protocolVersion":"2025-06-18",
            "capabilities":{"tools":{}, "resources":{}},
            "serverInfo":{"name":env!("CARGO_PKG_NAME"),"version":env!("CARGO_PKG_VERSION")}
        })),
        "ping" => Ok(json!({})),
        "tools/list" => Ok(json!({"tools":[{
            "name":"statusline","title":"Project and usage",
            "description":"Show the project, model, context, token counts and account limits.",
            "inputSchema":{"type":"object","properties":{}},
            "_meta":{"openai/ui":{"entrypoints":[{"type":"statusline","resourceUri":URI}]}}
        }]})),
        "tools/call" if params["name"] == "statusline" => Ok(json!({
            "content":[{"type":"text","text":format!("The statusline resource is {URI}.")}]
        })),
        "resources/list" => {
            Ok(json!({"resources":[{"name":"footer","uri":URI,"mimeType":"application/json"}]}))
        }
        "resources/templates/list" => Ok(json!({"resourceTemplates":[]})),
        "resources/read" if params["uri"] == URI => {
            let state = &params["_meta"]["com.openai/codex-statusline-state"];
            Ok(json!({"contents":[{
                "uri":URI,"mimeType":"application/json","text":footer::render(state).to_string()
            }]}))
        }
        "tools/call" | "resources/read" => Err((-32602, "Invalid parameters")),
        _ => Err((-32601, "Method not found")),
    }
}

fn main() -> io::Result<()> {
    let mut out = io::stdout().lock();
    for line in io::stdin().lock().lines() {
        let mut reply = json!({"jsonrpc":"2.0","id":null});
        let result = match serde_json::from_str::<Value>(&line?) {
            Err(_) => Err((-32700, "Parse error")),
            Ok(req) => match req["method"].as_str() {
                None => Err((-32600, "Invalid request")),
                Some(_) if req.get("id").is_none() => continue,
                Some(method) => {
                    reply["id"] = req["id"].clone();
                    respond(method, &req["params"])
                }
            },
        };
        match result {
            Ok(value) => reply["result"] = value,
            Err((code, message)) => reply["error"] = json!({"code":code,"message":message}),
        }
        writeln!(out, "{reply}")?;
        out.flush()?;
    }
    Ok(())
}
