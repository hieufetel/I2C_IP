# I2C_IP: trạng thái project

Cập nhật: 2026-12-17

## Checklist

### Thiết kế (RTL)
- [x] 5 module RTL: top, regs, master, fifo, filter
- [x] Đối chiếu với spec (I2C_Specification Rev 0.1)
- [x] Sửa lỗi 1: thiếu phát hiện bus busy
- [x] Sửa lỗi 2: tLOW / tHD;DAT dài hơn giá trị lập trình
- [x] Sửa lỗi 3: HOLD >= LCNT làm treo bus
- [ ] Lint (Verilator / slang) bằng một script

### Kiểm chứng (verification)
- [x] Testbench UVM theo cấu trúc UART (VIP, RAL, env, 22 test)
- [x] Compile-check bằng slang: 0 lỗi
- [x] Demo Icarus ghi rồi đọc lại: PASS (`sim/demo/`)
- [ ] Chạy 22 test UVM trên VCS (`make regress`)
- [ ] Sửa các test fail sau lần chạy đầu tiên
- [ ] Số liệu coverage (code + functional)
- [ ] Verification plan (vplan) gắn test với coverage
- [ ] SVA kiểm tra giao thức I2C / APB

### Tài liệu
- [x] README.md, VERIFICATION.md
- [x] Sơ đồ RTL draw.io, 9 trang (`docs/schematic/I2C_IP_ALL.drawio`)
- [ ] Đưa kết quả regression + coverage vào README

### Quản lý code
- [x] Khởi tạo git repo, push lên GitHub: https://github.com/hieufetel/I2C_IP (public)
- [ ] Script regression một lệnh và CI

## Cấu trúc thư mục

| Thư mục | Nội dung |
|---|---|
| `rtl/` | `i2c_top.sv`, `i2c_regs.sv`, `i2c_master.sv`, `i2c_fifo.sv`, `i2c_filter.sv` |
| `vip/apb_vip/` | APB agent: driver, monitor, sequencer, config, interface |
| `vip/i2c_vip/` | I2C agent: driver, monitor, sequencer, config, interface |
| `regmodel/` | RAL: reg block, adapter reg2apb, 13 thanh ghi trong `register/` |
| `sequences/` | cfg, cmd, rx_read, target, bus_master, apb read/write |
| `tb/` | testbench top, environment, scoreboard, timing checker, coverage |
| `testcases/` | base test + 22 test trong 6 nhóm (xem bên dưới) |
| `sim/` | Makefile (VCS), `compile.f`, `tb.f`, `rtl.f`, `regress.cfg` |
| `sim/demo/` | Demo Icarus: `demo_tb.sv`, `run_demo.ps1`, log, VCD, waveform PNG |
| `docs/schematic/` | Sơ đồ draw.io, ảnh preview, script sinh sơ đồ (`gen/`) |

## 22 test UVM

| Nhóm | Test | Trạng thái |
|---|---|---|
| sec1 thanh ghi | reg_reset, reg_access, cfg_lock | chưa chạy |
| sec2 truyền dữ liệu | write, read, combined, dir_change | chưa chạy |
| sec3 tốc độ / stretching | speed_mode (các chế độ), clock_stretch | chưa chạy |
| sec4 FIFO / HOLD | fifo_error, hold_write, hold_read | chưa chạy |
| sec5 lỗi / abort | addr_nack, data_nack, arbitration, user_abort, disable | chưa chạy |
| sec6 bus / ngắt | bus_busy, irq | chưa chạy |

## Lệnh hay dùng

```powershell
# Demo mô phỏng RTL bằng Icarus (trên máy này)
cd sim\demo; .\run_demo.ps1

# Regression UVM (trên server có VCS)
cd sim; make regress
```

## Ghi chú
- ICR.ABRT bị bỏ qua khi STOP của abort đang chạy: hành vi có chủ ý, đã ghi trong tài liệu.
- Bản backup testbench cũ: `work/I2C_IP_backup_2026-12-16`.
