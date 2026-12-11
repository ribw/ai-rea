#!/usr/bin/env python3
"""안건 18 교차검증용 독립 재집계 스크립트.

원본 파일(제미나이 협업본)에서 직접 집계해, 비서단 멤버가 노션에 적은
수치·구조 주장과 대조할 기준값을 출력한다. 읽기 전용.

실행: python3 verify_data.py
"""
import collections
import os
import sys
import zipfile

import openpyxl

from pathlib import Path

# 입력 파일 위치 (기본값: 작업공간의 attachments/2026-12-10)
#   1) 인자로 폴더를 주면 그 폴더의 *.xlsm / *.xlsx 를 사용한다
#      예) python3 verify_data.py ../../..//attachments/2026-12-10
#   2) 인자로 파일 하나를 주면 그 통합 문서(원본데이터 시트 포함)를 원본으로 쓴다
root_dir = Path(os.environ.get("LC_ROOT", Path(__file__).resolve().parents[2]))
DATA = Path(os.environ.get("LC_DATA_DIR", root_dir / "attachments/2026-12-10"))
XLSM = str(DATA / "지역사랑상품권_매출데이터_분석-1-ae5a41a11ae24fd08eafcc879f679073.xlsm")
XLSX = str(DATA / "지역사랑상품권_매출데이터_분석-d7277597601148f9be0d00d58bd35541.xlsx")
HDR = ["기준연월", "사용처지역코드", "업종코드", "업종코드명", "결제자성별", "결제자연령대",
       "결제건수", "결제금액", "카드사용금액", "휴대사용금액", "휴대이용자수",
       "읍면동코드", "읍면동명", "시도명"]


def won(v):
    return f"{v:,}"


def main():
    xlsm, xlsx = XLSM, XLSX
    arg = [a for a in sys.argv[1:] if not a.startswith("-")]
    if arg:
        p = Path(arg[0])
        if p.is_dir():
            hit = sorted(p.glob("*.xlsm"))
            xlsm = str(hit[0]) if hit else ""
            hit = sorted(p.glob("*.xlsx"))
            xlsx = str(hit[0]) if hit else ""
        else:
            xlsm = xlsx = str(p)

    missing = [x for x in (xlsm, xlsx) if not x or not Path(x).exists()]
    if missing:
        print("원본 파일을 찾지 못했습니다.")
        for m in missing:
            print("  -", m or "(없음)")
        print("공공데이터포털 원본 XLSM/XLSX를 같은 폴더에 두고, 폴더나 파일 경로를 인자로 주십시오.")
        print("  예) python3 verify_data.py /경로/attachments/2026-12-10")
        print("  예) python3 verify_data.py 지역사랑상품권_매출데이터_분석_완성본.xlsx")
        return 2

    print("=== 1. 워크북 구조 ===")
    books = {}
    for path in (xlsm, xlsx):
        wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
        books[path] = wb
        print(f"\n[{path.split('/')[-1]}]")
        for ws in wb.worksheets:
            print(f"  - {ws.title} (rows={ws.max_row}, cols={ws.max_column})")

    wb = openpyxl.load_workbook(xlsm, data_only=True)
    ws = wb["원본데이터"]
    print("\n원본데이터 헤더:", [ws.cell(1, c).value for c in range(1, ws.max_column + 1)])
    print("기준연월 셀 타입:", type(ws.cell(2, 1).value).__name__, repr(ws.cell(2, 1).value))

    rows = list(ws.iter_rows(min_row=2, values_only=True))
    print("데이터 행수:", len(rows))

    mon = collections.defaultdict(lambda: [0, 0, 0, 0, 0])   # rows, cnt, amt, card, hp
    reg = collections.defaultdict(lambda: [0, 0])
    ind = collections.defaultdict(lambda: [0, 0])
    emd_name = collections.defaultdict(int)
    emd_pair = collections.defaultdict(int)
    name_sido = collections.defaultdict(set)
    tot_cnt = tot_amt = 0
    diff_rows = 0
    diff_amt = 0
    for r in rows:
        m = str(r[0])[:7]
        cnt, amt, card, hp = r[6] or 0, r[7] or 0, r[8] or 0, r[9] or 0
        s = mon[m]
        s[0] += 1; s[1] += cnt; s[2] += amt; s[3] += card; s[4] += hp
        reg[r[13]][0] += cnt; reg[r[13]][1] += amt
        ind[r[3]][0] += cnt; ind[r[3]][1] += amt
        emd_name[r[12]] += amt
        emd_pair[(r[13], r[12])] += amt
        name_sido[r[12]].add(r[13])
        if amt != card + hp:
            diff_rows += 1; diff_amt += amt - card - hp
        tot_cnt += cnt; tot_amt += amt

    print("\n=== 2. 월별 ===")
    print("연월\t행수\t결제건수\t결제금액\t건당평균\t카드%")
    for m in sorted(mon):
        v = mon[m]
        print(f"{m}\t{v[0]}\t{won(v[1])}\t{won(v[2])}\t{v[2]/v[1]:,.0f}\t{v[3]/v[2]*100:.1f}")
    print(f"합계\t{len(rows)}\t{won(tot_cnt)}\t{won(tot_amt)}\t{tot_amt/tot_cnt:,.1f}")

    print("\n=== 3. 시도별 (매출 내림차순) ===")
    for k, v in sorted(reg.items(), key=lambda x: -x[1][1]):
        print(f"{k}\t{won(v[0])}\t{won(v[1])}\t{v[1]/tot_amt*100:.3f}%")
    top3 = sum(v[1] for _, v in sorted(reg.items(), key=lambda x: -x[1][1])[:3])
    print(f"시도 수={len(reg)}, 상위3 비중={top3/tot_amt*100:.3f}%")

    print("\n=== 4. 업종별 상위 10 ===")
    for k, v in sorted(ind.items(), key=lambda x: -x[1][1])[:10]:
        print(f"{k}\t{won(v[0])}\t{won(v[1])}\t{v[1]/tot_amt*100:.3f}%")
    print("업종 수:", len(ind))

    print("\n=== 5. 읍면동 TOP10 — 이름만 vs (시도,동) ===")
    print("[이름만 집계] (워크북 상위_제품_지역_TOP10 방식)")
    for k, v in sorted(emd_name.items(), key=lambda x: -x[1])[:10]:
        print(f"  {k}\t{won(v)}\t시도수={len(name_sido[k])}")
    print("[시도+동 집계]")
    pairs = sorted(emd_pair.items(), key=lambda x: -x[1])[:10]
    for k, v in pairs:
        print(f"  {k}\t{won(v)}")
    print("이름만 합계:", won(sum(sorted(emd_name.values(), reverse=True)[:10])))
    print("(시도,동) 합계:", won(sum(v for _, v in pairs)))
    print("동명 중복(2개 이상 시도):", sum(1 for s in name_sido.values() if len(s) > 1), "/", len(name_sido))

    print("\n=== 6. 카드/휴대 합계 정합성 ===")
    print(f"카드+휴대 != 결제금액 행: {diff_rows} / {len(rows)}, 차액 {won(diff_amt)}원 ({diff_amt/tot_amt*100:.3f}%)")

    print("\n=== 7. 파일 내 기존 분석시트 값 (요약) ===")
    for name in ("월별_매출분석", "월별_자동보고서"):
        if name not in wb.sheetnames:
            print(f"[{name}] 시트 없음(건너뜀)")
            continue
        sh = wb[name]
        print(f"[{name}]")
        for r in range(1, sh.max_row + 1):
            vals = [sh.cell(r, c).value for c in range(1, sh.max_column + 1)]
            if any(v is not None for v in vals):
                print(" ", vals)

    print("\n=== 8. 피벗테이블 정의 ===")
    z = zipfile.ZipFile(xlsm)
    pivots = [n for n in z.namelist() if "pivotTables/" in n and n.endswith(".xml")]
    print(pivots)
    if not pivots:
        print("피벗테이블 개체가 없는 통합 문서입니다(정적 요약 시트만 있음).")
        return 0
    xml = z.read(pivots[0]).decode("utf-8")
    import re
    print("name:", re.search(r'name="([^"]+)"', xml).group(1))
    print("location:", re.search(r'<location ref="([^"]+)"', xml).group(1))
    print("rowFields:", re.search(r"<rowFields.*?</rowFields>", xml).group(0))
    print("colFields:", re.search(r"<colFields.*?</colFields>", xml).group(0))
    print("dataFields:", re.search(r"<dataFields.*?</dataFields>", xml).group(0)[:300])
    print("필터(autoSort/filters 존재?):", "<autoSortScope" in xml, "| <filters" in xml)


if __name__ == "__main__":
    main()
