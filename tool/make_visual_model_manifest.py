"""Builds the visual-search model manifest from the artifact you are hosting
(docs/VISUAL_SEARCH.md §4).

The point of this script is that no value in the manifest is typed by hand:
the checksum and size come from the file itself, and the embedding dimension,
tensor names and input size are read off the ONNX graph. A manifest the app
refuses is better than one that installs the wrong bytes, so everything it
cannot establish is left for you to pass explicitly.

Usage:

    python tool/make_visual_model_manifest.py \\
        --file model_fp16.onnx \\
        --url https://cdn.example.com/models/dinov2-small-fp16.onnx \\
        [--model-id dinov2-small] [--version 1.0.0] \\
        [--min-app-version 2.4.1] [--min-score 0.5] [--out manifest.json]

`--file` may also be an https URL, which is downloaded to a temporary file,
hashed and discarded — handy for checking a manifest against what a CDN is
really serving.

Needs `onnxruntime` to read the graph. Without it the script still produces the
checksum and size and tells you which fields to fill in.
"""
import argparse
import hashlib
import json
import os
import sys
import tempfile
import urllib.request

CHUNK = 1 << 16


def sha256_and_size(path):
    digest = hashlib.sha256()
    size = 0
    with open(path, 'rb') as handle:
        while True:
            chunk = handle.read(CHUNK)
            if not chunk:
                break
            digest.update(chunk)
            size += len(chunk)
    return digest.hexdigest(), size


def download(url):
    if not url.lower().startswith('https://'):
        sys.exit('--file must be a local path or an https URL')
    handle, path = tempfile.mkstemp(suffix='.onnx')
    os.close(handle)
    print('downloading %s' % url, file=sys.stderr)
    urllib.request.urlretrieve(url, path)  # noqa: S310 - https enforced above
    return path


def read_graph(path):
    """Input/output names and shapes, read from the model itself."""
    try:
        import onnxruntime as ort
    except ImportError:
        print('onnxruntime is not installed: the graph fields are left blank', file=sys.stderr)
        return None

    session = ort.InferenceSession(path, providers=['CPUExecutionProvider'])
    inputs = session.get_inputs()
    outputs = session.get_outputs()
    if len(inputs) != 1:
        sys.exit('expected exactly one input, found %d' % len(inputs))

    shape = inputs[0].shape
    # NCHW with the spatial dims fixed, or dynamic (a DINOv2 export accepts any
    # size) — in which case the training resolution is the right default.
    height = shape[2] if isinstance(shape[2], int) else 224
    width = shape[3] if isinstance(shape[3], int) else 224

    out = outputs[0]
    dims = [d for d in out.shape if isinstance(d, int)]
    if not dims:
        sys.exit('could not read the output dimension from %s' % out.name)
    # [batch, tokens, dim] -> dim; [batch, dim] -> dim. The app reads the first
    # `dim` floats of the flattened output, which is the CLS token either way.
    dimension = dims[-1]

    return {
        'inputName': inputs[0].name,
        'outputName': out.name,
        'inputWidth': width,
        'inputHeight': height,
        'embeddingDimension': dimension,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--file', required=True, help='the .onnx file you are hosting (path or https URL)')
    parser.add_argument('--url', required=True, help='the https URL the app will download it from')
    parser.add_argument('--model-id', default='dinov2-small')
    parser.add_argument('--version', default='1.0.0')
    parser.add_argument('--platform', default='any', choices=['any', 'android', 'ios', 'windows', 'macos', 'linux'])
    parser.add_argument('--min-app-version', default=None, help='apps older than this will not install it')
    parser.add_argument('--min-score', type=float, default=0.5,
                        help="cosine floor for a match; 0.5 is the server's calibrated MATCH_THRESHOLD")
    parser.add_argument('--preprocessing-version', default='1')
    parser.add_argument('--provider', default='CPU', choices=['CPU', 'XNNPACK', 'NNAPI', 'CORE_ML'])
    parser.add_argument('--out', default=None, help='write here instead of stdout')
    args = parser.parse_args()

    if not args.url.lower().startswith('https://'):
        sys.exit('--url must be https: the app refuses anything else')

    temporary = None
    path = args.file
    if path.lower().startswith('http://') or path.lower().startswith('https://'):
        temporary = path = download(path)

    try:
        checksum, size = sha256_and_size(path)
        graph = read_graph(path)
    finally:
        if temporary:
            os.unlink(temporary)

    manifest = {
        'modelId': args.model_id,
        'version': args.version,
        'platform': args.platform,
        'format': 'onnx',
        'downloadUrl': args.url,
        'sha256': checksum,
        'sizeBytes': size,
        'embeddingDimension': graph['embeddingDimension'] if graph else 0,
        'inputWidth': graph['inputWidth'] if graph else 0,
        'inputHeight': graph['inputHeight'] if graph else 0,
        'inputName': graph['inputName'] if graph else 'pixel_values',
        'outputName': graph['outputName'] if graph else 'last_hidden_state',
        'minimumAppVersion': args.min_app_version,
        'preprocessingVersion': args.preprocessing_version,
        'minScore': args.min_score,
        'provider': args.provider,
    }

    body = json.dumps(manifest, indent=2) + '\n'
    if args.out:
        with open(args.out, 'w', encoding='utf-8', newline='\n') as handle:
            handle.write(body)
        print('wrote %s' % args.out, file=sys.stderr)
    else:
        sys.stdout.write(body)

    if not graph:
        print('\nFill in embeddingDimension, inputWidth and inputHeight before serving this '
              'manifest: the app rejects zeros.', file=sys.stderr)


if __name__ == '__main__':
    main()
