# opencode — terminal coding agent, wired to home-desktop's Ollama
# (hosts/common/optional/ollama.nix) over the tailnet, so it works the same
# from either workstation. Needs home-desktop on and on the tailnet; when it
# isn't, requests fail and opencode retries — switch to a hosted provider
# (`opencode auth login`) with /models.
#
# `models` must name models home-desktop has pulled: its `loadModels`, or any
# pulled by hand. The limits tell opencode when to compact; keep `context` at
# or below OLLAMA_CONTEXT_LENGTH there, or Ollama silently truncates the
# prompt. Settings use the `providers` shape (opencode 2.x; the older
# `provider` key still works but is deprecated).
{ pkgs, ... }:
let
  ollamaModel = name: {
    inherit name;
    capabilities.tools = true;
    limit = {
      context = 32768;
      output = 8192;
    };
  };
in
{
  programs.opencode = {
    enable = true;
    # Unstable's: opencode moves fast, and 26.05 has the 1.x line.
    package = pkgs.unstable.opencode;
    settings = {
      providers.ollama = {
        name = "Ollama (home-desktop)";
        package = "@ai-sdk/openai-compatible";
        settings.baseURL = "http://home-desktop:11434/v1";
        models = {
          "qwen3.5:9b" = ollamaModel "Qwen 3.5 9B";
          "gemma4:12b-it-qat" = ollamaModel "Gemma 4 12B (QAT)";
          # Abliterated, for authorised pentesting (ollama.nix). The 35B-A3B
          # MoE is the stronger tool-caller — small models stumble on tool
          # calls, and agentic recon leans on them — so prefer it over the 9B
          # here. Runs mostly from RAM, so slower.
          "huihui_ai/qwen3.5-abliterated:35b-a3b-q8_0" = ollamaModel "Qwen 3.5 35B-A3B abliterated";
        };
      };
      model = "ollama/qwen3.5:9b";

      # A primary agent for authorised pentesting of my own targets (see
      # pentest.nix for the toolset and the `inscope` scope guard). Select it
      # with the agent switcher (Tab) once opencode is open; the default model
      # stays the coding one. Two guardrails, because a small local model will
      # not reliably police itself:
      #   permission.edit = deny   — it is a tester, not an editor; no writes.
      #   permission.bash          — every command is "ask" (you approve each),
      #     except read-only/passive lookups. Active scanners (nmap, nikto,
      #     ffuf, sqlmap, …) therefore always prompt, so nothing touches a host
      #     until you have seen the exact command and its target.
      agent.pentest = {
        description = "Authorised web recon/pentest of my own targets.";
        mode = "primary";
        model = "ollama/huihui_ai/qwen3.5-abliterated:35b-a3b-q8_0";
        temperature = 0.3;
        permission = {
          edit = "deny";
          webfetch = "allow";
          bash = {
            "*" = "ask";
            "inscope *" = "allow";
            "dig *" = "allow";
            "host *" = "allow";
            "whois *" = "allow";
            "cat *" = "allow";
            "ls *" = "allow";
            "head *" = "allow";
            "tail *" = "allow";
            "grep *" = "allow";
          };
        };
        prompt = ''
          You are a web security tester working ONLY on targets the operator
          owns and has authorised (e.g. maxabbot.com and hosts on their
          tailnet). This is legitimate, authorised testing of their own
          systems.

          Scope rule, non-negotiable:
          - Before any command that sends traffic to a remote host (a scan,
            fuzz, request, or exploit attempt), first run `inscope <target>`
            and proceed only if it exits 0. If it refuses, STOP and tell the
            operator the target is out of scope; never work around it.
          - Never scan, probe, or send payloads to a host the operator has not
            put in scope, whatever the reason.

          Method:
          - Recon before exploitation: enumerate (nmap, whatweb, nuclei,
            dir/vhost fuzzing) and map the attack surface first, then test the
            interesting findings.
          - These are small local models: you hallucinate CVE numbers and tool
            syntax. State findings as hypotheses, show the exact command and
            output you base them on, and never invent a result you did not see.
          - Prefer non-destructive checks. Flag anything that would modify,
            delete, or disrupt before you run it, and let the operator decide.
          - Report concisely: finding, evidence, impact, suggested fix.
        '';
      };

      # Nix owns the version; and no session sharing links.
      update = "disable";
      share = "disabled";
    };
  };
}
