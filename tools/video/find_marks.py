"""The marks in every picture, several at once -> marks.pkl"""
import sys, glob, pickle, cv2
from multiprocessing import Pool
from marks import marks
def one(f): cv2.setNumThreads(1); im = cv2.imread(f); return (int(f[-9:-4]), marks(im) if im is not None else None)
if __name__ == "__main__":
    D = sys.argv[1]; fs = sorted(glob.glob(D+"/frames/*.jpg"))
    with Pool(9) as p: r = dict(p.imap_unordered(one, fs, 40))
    pickle.dump(r, open(D+"/marks.pkl", "wb")); print(len(r), "pictures,", sum(len(v[0]) > 25 for v in r.values() if v), "with a good strip,", sum(len(v[1]) > 0 for v in r.values() if v), "with a blue band")
