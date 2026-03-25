/*
 * tail - Print last N lines of a file, with optional offset tracking
 * Lightweight replacement for PowerShell Get-Content -Tail
 * Compatible: XP SP3 ~ Win11, Linux, macOS
 *
 * Byte-level operation: works with any encoding (UTF-8, CP949, etc.)
 * because 0x0A is the line terminator in all relevant encodings.
 *
 * Modes:
 *   tail -n <lines> <file>                          Legacy (last N lines, strips trailing \n)
 *   tail -n <lines> --report-offset <file>          Initial + offset (last N lines, raw output)
 *   tail --from-offset <N> --report-offset <file>   Follow-up (bytes from N to EOF, raw output)
 *
 * Exit codes: 0=success, 1=error, 2=file rotation (file smaller than offset)
 *
 * Note: long is 32-bit on i686 MinGW (2GB file limit).
 * This is acceptable for log files which are typically rotated well under this limit.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BUF_SIZE 4096

struct options {
    int n_lines;         /* -n value (0 = not set) */
    long from_offset;    /* --from-offset value (-1 = not set) */
    int report_offset;   /* --report-offset flag */
    const char *filepath;
};

static void usage(const char *prog) {
    fprintf(stderr,
        "Usage:\n"
        "  %s -n <lines> <file>\n"
        "  %s -n <lines> --report-offset <file>\n"
        "  %s --from-offset <N> --report-offset <file>\n",
        prog, prog, prog);
}

static int parse_args(int argc, char *argv[], struct options *opts) {
    opts->n_lines = 0;
    opts->from_offset = -1;
    opts->report_offset = 0;
    opts->filepath = NULL;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-n") == 0) {
            if (i + 1 >= argc) {
                fprintf(stderr, "Error: -n requires a value\n");
                return 1;
            }
            opts->n_lines = atoi(argv[++i]);
            if (opts->n_lines <= 0) {
                fprintf(stderr, "Error: line count must be positive\n");
                return 1;
            }
        } else if (strcmp(argv[i], "--from-offset") == 0) {
            if (i + 1 >= argc) {
                fprintf(stderr, "Error: --from-offset requires a value\n");
                return 1;
            }
            opts->from_offset = atol(argv[++i]);
            if (opts->from_offset < 0) {
                fprintf(stderr, "Error: offset must be non-negative\n");
                return 1;
            }
        } else if (strcmp(argv[i], "--report-offset") == 0) {
            opts->report_offset = 1;
        } else if (argv[i][0] == '-') {
            fprintf(stderr, "Error: unknown flag '%s'\n", argv[i]);
            return 1;
        } else {
            opts->filepath = argv[i];
        }
    }

    /* Validate: -n and --from-offset are mutually exclusive */
    if (opts->n_lines > 0 && opts->from_offset >= 0) {
        fprintf(stderr, "Error: -n and --from-offset are mutually exclusive\n");
        return 1;
    }

    /* Validate: --from-offset requires --report-offset */
    if (opts->from_offset >= 0 && !opts->report_offset) {
        fprintf(stderr, "Error: --from-offset requires --report-offset\n");
        return 1;
    }

    /* Validate: must have either -n or --from-offset */
    if (opts->n_lines <= 0 && opts->from_offset < 0) {
        return 1;
    }

    /* Validate: filepath required */
    if (!opts->filepath) {
        return 1;
    }

    return 0;
}

/* Copy bytes from current file position to stdout */
static void copy_to_stdout(FILE *fp, long bytes) {
    unsigned char buf[BUF_SIZE];
    long remaining = bytes;
    while (remaining > 0) {
        size_t to_read = (remaining < BUF_SIZE) ? (size_t)remaining : BUF_SIZE;
        size_t bytes_read = fread(buf, 1, to_read, fp);
        if (bytes_read == 0) break;
        fwrite(buf, 1, bytes_read, stdout);
        remaining -= (long)bytes_read;
    }
}

int main(int argc, char *argv[]) {
    struct options opts;

    if (argc < 3 || parse_args(argc, argv, &opts) != 0) {
        usage(argv[0]);
        return 1;
    }

    FILE *fp = fopen(opts.filepath, "rb");
    if (!fp) {
        fprintf(stderr, "Error: cannot open '%s'\n", opts.filepath);
        return 1;
    }

    if (fseek(fp, 0, SEEK_END) != 0) {
        fprintf(stderr, "Error: cannot seek in '%s'\n", opts.filepath);
        fclose(fp);
        return 1;
    }

    long filesize = ftell(fp);

    /* --from-offset mode: read from offset to EOF */
    if (opts.from_offset >= 0) {
        if (filesize < 0 || opts.from_offset > filesize) {
            /* File rotation: file is smaller than expected offset */
            fclose(fp);
            return 2;
        }

        /* Print offset header */
        printf("@WINTAIL:%ld\n", filesize);

        if (opts.from_offset < filesize) {
            fseek(fp, opts.from_offset, SEEK_SET);
            copy_to_stdout(fp, filesize - opts.from_offset);
        }
        /* else: from_offset == filesize → no new data, header only */

        fclose(fp);
        return 0;
    }

    /* -n mode: last N lines */
    if (filesize <= 0) {
        if (opts.report_offset) {
            printf("@WINTAIL:%ld\n", filesize > 0 ? filesize : 0L);
        }
        fclose(fp);
        return 0;
    }

    /*
     * Scan backwards from EOF counting newlines.
     * Find the position just after the (n)-th newline from the end.
     * If the file ends with '\n', skip that trailing newline.
     */
    unsigned char buf[BUF_SIZE];
    long pos = filesize;
    int newline_count = 0;
    int trailing_newline = 0;
    long start_pos = 0;

    while (pos > 0 && newline_count <= opts.n_lines) {
        long chunk = (pos < BUF_SIZE) ? pos : BUF_SIZE;
        pos -= chunk;

        fseek(fp, pos, SEEK_SET);
        size_t bytes_read = fread(buf, 1, (size_t)chunk, fp);

        for (long i = (long)bytes_read - 1; i >= 0; i--) {
            if (buf[i] == '\n') {
                if (pos + i + 1 == filesize) {
                    trailing_newline = 1;
                    continue;
                }
                newline_count++;
                if (newline_count == opts.n_lines) {
                    start_pos = pos + i + 1;
                    goto found;
                }
            }
        }
    }

    start_pos = 0;

found:
    if (opts.report_offset) {
        /* Offset mode: print header, then raw content (no trailing \n stripping) */
        printf("@WINTAIL:%ld\n", filesize);
        fseek(fp, start_pos, SEEK_SET);
        copy_to_stdout(fp, filesize - start_pos);
    } else {
        /* Legacy mode: strip trailing newline (original behavior) */
        fseek(fp, start_pos, SEEK_SET);
        long end_pos = trailing_newline ? filesize - 1 : filesize;
        copy_to_stdout(fp, end_pos - start_pos);
    }

    fclose(fp);
    return 0;
}
