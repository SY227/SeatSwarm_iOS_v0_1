"""RG-6. A blank worksheet or a text attachment cannot stand in for the trace."""
import tempfile
import zipfile
from pathlib import Path
from release_check import device_trace


def check():
    with tempfile.TemporaryDirectory() as temporary:
        base = Path(temporary)
        example = dict(trace='concert.trace', notes='Fixture 0.3 ms/s')
        assert not device_trace(base, example)
        trace = base / example['trace']
        trace.mkdir()
        assert not device_trace(base, example)
        (trace/'data').write_bytes(b'synthetic test data')
        assert device_trace(base, example)
        assert not device_trace(base, dict(example, notes=''))
        (base/'device-pass.csv').write_text('worksheet')
        assert not device_trace(base, dict(example, trace='device-pass.csv'))
        with zipfile.ZipFile(base/'concert.zip','w') as archive:
            archive.write(trace/'data', 'concert.trace/data')
        assert device_trace(base, dict(example, trace='concert.zip'))
        assert not device_trace(base, dict(example, trace='../concert.zip'))


if __name__ == '__main__':
    check()
    print('RG-6 trace fixtures passed. Device results require the signed sheets.')
