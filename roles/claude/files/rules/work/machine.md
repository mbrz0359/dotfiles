# This machine

- The user manages this machine with Ansible. Before you install or configure system software, tell the user what to add to the playbook instead of changing the machine by hand. This includes tools managed by mise: `mise install`, `mise use`, and `mise exec <tool>@<version>`, which installs as a side effect.
