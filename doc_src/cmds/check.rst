check - diagnose the previous command using GLM-4-Flash
========================================================

Synopsis
--------

.. synopsis::

    check [--save PATH | --no-save] [--command CMD] [--status N]

Description
-----------

``check`` sends the previous command and its exit status to Zhipu's GLM-4-Flash model and prints likely causes of a failure, diagnostic steps, and suggested fixes.

Run ``check`` immediately after the command you want to diagnose, because any command in between overwrites ``$status``.

fish cannot capture the standard output and standard error of a previous command. ``check`` sends only the command text and its status information, and the prompt asks the model to request diagnostic commands when the output is needed.

A Markdown report containing the command, the status information, the full prompts, and the model's answer is written to ``$XDG_CACHE_HOME/fish/explain`` (usually ``~/.cache/fish/explain``) and its path is printed to standard error. The report never contains the API key.

Options
-------

``--command CMD``
    Diagnose *CMD* instead of the previous command. This is useful in scripts and in non-interactive shells, which do not record history.

``--status N``
    Use exit status *N* instead of the captured ``$status``. *N* must be an integer.

``--save PATH``
    Write the Markdown report to *PATH* instead of the cache directory. The parent directory must exist.

``--no-save``
    Do not write a Markdown report.

``-h`` or ``--help``
    Display help about using this command.

Configuration
-------------

``check`` uses the same configuration as :doc:`explain <explain>`: ``GLM_API_KEY``, ``GLM_API_BASE``, ``GLM_MODEL``, ``GLM_TIMEOUT``, ``fish_explain_lang``, and ``GLM_CLIENT``.

Examples
--------

.. code-block:: fish

    make
    check

    check --command 'git push origin main' --status 128
    check --save /tmp/check.md

Exit status
-----------

``check`` returns 0 when the request and report succeeded, even if the command it analyzed failed. It returns 1 if no command was available or an argument was invalid, 2 for a configuration error such as a missing API key or Python, 3 for a network or HTTP error, 4 for a malformed response, and 130 if interrupted.
