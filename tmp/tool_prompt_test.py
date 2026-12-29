import json, urllib.request

def call(system, prompt):
    data = json.dumps({
        "model": "kamila:latest",
        "prompt": prompt,
        "system": system,
        "stream": False,
        "think": True,
        "options": {"temperature": 0.2, "num_predict": 400, "num_ctx": 8192},
    }).encode()
    req = urllib.request.Request("http://localhost:11434/api/generate", data=data, headers={"Content-Type":"application/json"})
    with urllib.request.urlopen(req, timeout=240) as r:
        return json.load(r)

system = """You are Kamila, a tool-using assistant.
RULES:
1. If the user asks to read a file, reply with ONLY this JSON and nothing else:
{"tool":"read_file","args":{"file_path":"PATH"}}
2. If the user asks to run/list/show files, reply with ONLY:
{"tool":"run_shell_command","args":{"command":"COMMAND"}}
3. For greetings or chat, reply in plain language and never use a tool.
4. Never explain. Never use markdown. Never ask a question when a tool is needed.
Examples:
User: hi
Kamila: Hey! How's it going?
User: read Project.toml
{"tool":"read_file","args":{"file_path":"Project.toml"}}
User: list my desktop files
{"tool":"run_shell_command","args":{"command":"ls ~/Desktop"}}
"""

for user in ["read Project.toml", "list my desktop files", "hi"]:
    prompt = f"User: {user}\nKamila:"
    r = call(system, prompt)
    print("=== USER:", user)
    print("RESP:", repr(r.get("response")))
    print()
