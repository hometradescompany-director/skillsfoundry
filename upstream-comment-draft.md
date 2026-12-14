# Proposed comment — PowerToys #51173

Thanks for proposing this. I have a small, local PowerShell prototype that validates a developer-specific use case for the existing Snippets design.

Would an optional command/evidence distinction be useful within this extension (or a follow-up)? A command snippet would carry an explicit shell label and offer copy-only by default; captured terminal output would remain evidence rather than be inferred to be executable. No automatic execution, paste simulation, clipboard monitoring, or new package.

I verified the prototype on Windows 11: 16/16 synthetic checks across two runs, literal command and multiline evidence round trips through the actual Windows clipboard, and an independent WinForms clipboard read. The prototype is not a PowerToys implementation.

If this fits the proposed data model, I'd be happy to contribute a narrowly scoped test or implementation after agreeing the direction with the author and maintainers. I'd prefer to build on your existing proposal rather than duplicate it.

Status: draft only; not published.
