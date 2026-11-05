# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "click>=8.5.0",
#     "pymupdf4llm>=1.28.2",
# ]
# ///

import pymupdf4llm
import click

CONTEXT_SETTINGS = dict(help_option_names=["-h", "--help"])


@click.command(context_settings=CONTEXT_SETTINGS)
@click.argument("file", help="pdf file to convert")
def main(file: str):
    """Wrapper around pymupdf4llm to convert pdf to markdown. Prints to stdout"""
    md = pymupdf4llm.to_markdown(file)
    print(md)


if __name__ == "__main__":
    main()
