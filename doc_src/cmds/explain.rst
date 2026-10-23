explain - explain a command using GLM-4-Flash
==============================================

Synopsis
--------

.. synopsis::

    explain [--save PATH | --no-save] [--buffer] [--command CMD] [COMMAND ...]

Description
-----------

``explain`` sends a command to Zhipu's GLM-4-Flash model and prints an explanation of what the command does, along with its risks and common failure modes.

A Markdown report containing the command, the full prompts, and the model's answer is written to ``$XDG_CACHE_HOME/fish/explain`` (usually ``~/.cache/fish/explain``) and its path is printed to standard error. The report can be handed to a stronger model for further analysis. The report never contains the API key.

The command to explain is chosen in this order:

1. The value of ``--command``.
2. The positional arguments. They are joined with spaces, preserving quoting.
3. The current command-line buffer, when ``explain`` runs from a key binding.
4. The most recent command from history.

Because options are parsed only up to the first non-option argument, options must be given *before* the command. Use ``--`` to force everything that follows to be treated as command text.

Options
-------

``--save PATH``
    Write the Markdown report to *PATH* instead of the cache directory. The parent directory must exist.

``--no-save``
    Do not write a Markdown report.

``--buffer``
    Explain the current command-line buffer. This only works in an interactive shell with a non-empty buffer. It is useful in a key binding:

    .. code-block:: fish

        bind \cy 'explain --buffer'

``--command CMD``
    Explain *CMD* verbatim. This is the unambiguous form for complex commands.

``-h`` or ``--help``
    Display help about using this command.

Configuration
-------------

``explain`` reads the following environment variables:

``GLM_API_KEY``
    The Zhipu API key. This is required unless ``GLM_CLIENT`` is set. It is never printed, stored in the report, or passed in process arguments.

``GLM_API_BASE``
    The full chat-completions endpoint URL. Defaults to ``https://open.bigmodel.cn/api/paas/v4/chat/completions``. ``http://`` is only accepted for localhost.

``GLM_MODEL``
    The model id. Defaults to ``glm-4-flash``.

``GLM_TIMEOUT``
    The request timeout in seconds. Defaults to ``60``.

``fish_explain_lang``
    The language the model should answer in. Defaults to ``简体中文``.

``GLM_CLIENT``
    Run this command instead of the bundled Python client. It must accept ``--system=TEXT`` and read the user prompt from standard input, and it is used for offline testing and alternative providers.

Examples
--------

.. code-block:: fish

    explain 'tar -xzf archive.tgz'
    explain --save /tmp/explain.md 'make -j8'
    explain --command 'git rebase -i HEAD~3'

Exit status
-----------

``explain`` returns 0 on success. It returns 1 if no command was available or an argument was invalid, 2 for a configuration error such as a missing API key or Python, 3 for a network or HTTP error, 4 for a malformed response, and 130 if interrupted.
