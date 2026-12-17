"""Regression for missing, duplicated, slow and mismatched G3 evidence."""
from contextlib import redirect_stdout
import io
import replays


def check():
    data = [['Debug' if n < 20 else 'Release', str(n % 20 + 1), 'SEAT_QA_PASS 18600 20ec41eedc13b23c',
             'PASS S-F=B S-K=B commits=2 own=1 outside=1 worse=1 chains=1 size=3 '
             'dispatchCPUus=91.33,625.46 stampDispatchMS=0.29,100.00'] for n in range(40)]
    replays.check(data)
    for altered in [data[:-1],data+[data[0]],
                    [[*r[:2],'SEAT_QA_PASS 1234 aaaa',r[3]] for r in data],
                    data[:-1]+[[*data[-1][:3],data[-1][3].replace('100.00','233.45')]],
                    data[:-1]+[[*data[-1][:2],'SEAT_QA_PASS 14400 fff',data[-1][3]]],
                    data[:-1]+[[*data[-1][:3],'FAIL no stamp']]]:
        try:
            replays.check(altered)
        except ValueError:
            continue
        raise ValueError('Accepted corrupt or missing G3 evidence')


if __name__ == '__main__':
    with redirect_stdout(io.StringIO()):
        check()
    print('G3 validator rejects dropped rows, duplicates, the old slow stamp, hash drift and absent probes.')
