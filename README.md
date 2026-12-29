# Thiết kế trò chơi Brick Breaker trên FPGA sử dụng giao tiếp VGA

**Sinh viên:** Bùi Hồng Hạnh – DT070214 – L02  
**Học phần:** Thực tập cơ sở 2  
**Giảng viên hướng dẫn:** ThS. Nguyễn Thanh Ngọc  
**Đơn vị:** Khoa Điện tử - Vi mạch, Học viện Kỹ thuật Mật mã

[Video demo sản phẩm](https://drive.google.com/file/d/1ZlyLcEG_GaOHELX1MJUwQIUbM5M99Ahu/view?usp=sharing) · [Mã nguồn Verilog](rtl/) · [Testbench](tb/) · [File ràng buộc XDC](constrs/) · [Bitstream](bitstream/brick_breaker_top.bit) · [Báo cáo Vivado](reports/)

## 1. Giới thiệu

Brick Breaker là trò chơi phá gạch được thiết kế bằng Verilog HDL và triển khai trực tiếp trên kit FPGA Digilent Arty A7-35T. Người chơi điều khiển thanh đỡ bằng các nút nhấn trên kit để phản xạ bóng, phá gạch và hoàn thành các cấp độ.

Hệ thống xử lý toàn bộ logic trò chơi và tạo hình ảnh VGA bằng phần cứng, không sử dụng CPU, hệ điều hành hoặc bộ nhớ khung hình (Frame Buffer).

### Tính năng chính

- Hiển thị VGA 640 × 480 pixel, tần số làm tươi xấp xỉ 60 Hz.
- Ba cấp độ với độ khó tăng dần, gồm gạch thường, gạch cứng và gạch xi măng.
- Quản lý điểm số (Score), điểm cao nhất (High Score), số mạng (Lives) và Coin.
- Bảy trạng thái trò chơi: IDLE, PLAY, PAUSE, GAME OVER, WIN, SHOP và LEVEL COMPLETE.
- Sinh vật phẩm hỗ trợ bằng LFSR 16 bit.
- Cửa hàng tích hợp cho phép xem trước, mua và trang bị màu sắc cho bóng, nền và thanh đỡ.

| Quá trình chơi | Hoàn thành cấp độ |
| :---: | :---: |
| <img src="images/gameplay.jpeg" alt="Trò chơi Brick Breaker trên màn hình VGA" width="420"> | <img src="images/level_complete.jpeg" alt="Thông báo hoàn thành cấp độ" width="420"> |

## 2. Phần cứng và công cụ thiết kế

| Thành phần | Thông số |
| --- | --- |
| Kit FPGA | Digilent Arty A7-35T |
| FPGA | Artix-7 — `xc7a35ticsg324-1L` |
| Module hiển thị | Digilent Pmod VGA (cổng JA và JB) |
| Màn hình | Màn hình hỗ trợ VGA 640 × 480 |
| Clock nguồn | 100 MHz |
| Clock pixel | 25 MHz |
| Tần số làm tươi thực tế | ≈ 59,52 Hz |
| Định dạng màu | RGB444 (12 bit) |
| Công cụ | AMD Xilinx Vivado 2022.2, Vivado XSim |
| Ngôn ngữ | Verilog HDL |

<p align="center">
  <img src="images/hardware.png" alt="Kit Digilent Arty A7-35T kết nối Pmod VGA" width="440">
</p>

## 3. Kiến trúc và nguyên lý hoạt động

### Sơ đồ khối

![Sơ đồ khối tổng thể hệ thống Brick Breaker](images/block_diagram.png)

### Cấu trúc các module trong Vivado

<p align="center">
  <img src="images/module_hierarchy.png" alt="Phân cấp module và testbench trong Vivado" width="430">
</p>

1. **Clock Divider:** sử dụng bộ đếm đồng bộ 2 bit, chia xung 100 MHz xuống 25 MHz. Module top-level đồng bộ hóa quá trình giải phóng reset.
2. **VGA Controller:** sử dụng hai bộ đếm để tạo tọa độ quét, HSYNC, VSYNC và tín hiệu `video_on`. Mỗi khung hình gồm 800 × 525 chu kỳ pixel, trong đó vùng hiển thị là 640 × 480.
3. **Input Controller:** đồng bộ tín hiệu từ các nút nhấn, chống dội 10 ms và tạo xung Start/Pause kéo dài một chu kỳ clock.
4. **Game Logic:** quản lý FSM, tọa độ bóng, thanh đỡ, va chạm, gạch, cấp độ, điểm số, số mạng và giao dịch trong Shop. Chuyển động được cập nhật theo sườn xuống của VSYNC.
5. **Power-up LFSR:** sử dụng thanh ghi dịch phản hồi tuyến tính 16 bit để quyết định sinh vật phẩm khi gạch bị phá, đồng thời kiểm tra quá trình rơi và thu thập vật phẩm.
6. **Video Renderer:** xác định màu RGB444 trực tiếp từ tọa độ quét và trạng thái các đối tượng, không cần Frame Buffer.

Module cấp cao nhất `brick_breaker_top` kết nối toàn bộ các khối và đưa tín hiệu RGB, HSYNC, VSYNC ra Pmod VGA.

## 4. Cơ chế trò chơi

### Các loại gạch

| Loại gạch | Đặc điểm | Điểm | Coin |
| --- | --- | ---: | ---: |
| Gạch thường | Phá sau một lần va chạm | +10 | +10 |
| Gạch cứng | Chuyển thành gạch thường sau va chạm đầu tiên | +10 | 0 |
| Gạch xi măng | Không thể phá hủy | 0 | 0 |

Trường hợp gạch cứng đã chuyển thành gạch thường, lần phá tiếp theo được tính điểm và coin như gạch thường.

### Cấp độ

| Cấp độ | Gạch thường | Gạch cứng | Gạch xi măng |
| --- | ---: | ---: | ---: |
| Level 1 | 6 | 0 | 0 |
| Level 2 | 12 | 0 | 2 |
| Level 3 | 14 | 4 | 2 |

Cấp độ hoàn thành khi không còn bất kỳ gạch thường hay gạch cứng nào. Gạch xi măng không cần phá.

### Vật phẩm hỗ trợ (Power-up)

| Vật phẩm | Hiệu ứng |
| --- | --- |
| Extra Life | Tăng 1 mạng, tối đa 5 mạng |
| Expand Paddle | Tăng chiều rộng thanh đỡ từ 80 lên 120 pixel trong tối đa 600 khung hình PLAY (khoảng 10,08 giây) |
| Bonus Score | Cộng 50 điểm và 50 coin |

Vật phẩm có thể được sinh khi phá gạch nếu chưa có vật phẩm nào đang hoạt động và thỏa mãn điều kiện từ LFSR. Xác suất sinh danh định là 37,5% nếu các bit lấy mẫu gần phân bố đều; tỷ lệ thực tế phụ thuộc vào thời điểm phá gạch.

### Cửa hàng (Shop)

Mỗi danh mục có một màu mặc định miễn phí và ba màu có thể mở khóa bằng coin.

| Danh mục | Giá mỗi màu cần mở khóa |
| --- | ---: |
| BALL — Bóng | 30 coin |
| BACKGROUND — Nền | 50 coin |
| PADDLE — Thanh đỡ | 70 coin |

Shop hỗ trợ xem trước màu, kiểm tra số dư, mua màu và trang bị lại màu đã sở hữu mà không mất thêm coin. Điểm cao nhất, coin và dữ liệu Shop được giữ khi chuyển cấp hoặc chơi lại, nhưng mất khi reset cứng hoặc mất nguồn.

## 5. Hướng dẫn chơi trên kit FPGA

| Nút nhấn | Trong trò chơi | Trong Shop |
| --- | --- | --- |
| BTN0 | Di chuyển sang phải | Lựa chọn tiếp theo |
| BTN1 | Di chuyển sang trái | Lựa chọn trước đó |
| BTN2 | Start / Pause / Resume / chuyển cấp | Xem trước hoặc xác nhận |
| BTN3 | Reset hệ thống | Reset hệ thống |
| BTN0 + BTN1 | Mở Shop từ IDLE hoặc PAUSE | Hủy Preview hoặc thoát Shop |

- Nhấn BTN2 để bắt đầu và phát bóng từ IDLE.
- Điều khiển thanh đỡ để giữ bóng trong sân chơi và phá các viên gạch.
- Sau LEVEL COMPLETE, nhấn BTN2 để chuyển cấp; nhấn BTN2 thêm lần nữa để phát bóng.
- Để mua màu, mở Shop bằng BTN0 + BTN1 khi trò chơi đang IDLE hoặc PAUSE. Dùng BTN0/BTN1 để chọn danh mục và màu, BTN2 để xem trước hoặc xác nhận. Nếu không đủ coin, giao dịch không được thực hiện.
- LD4 và LD5 báo điều hướng phải/trái; LD6 sáng khi trò chơi ở trạng thái PAUSE.

## 6. Cấu trúc repository

```text
Brick-Breaker-FPGA/
├── rtl/
│   ├── brick_breaker_top.v
│   ├── clk_div_25mhz.v
│   ├── vga_controller.v
│   ├── input_controller.v
│   ├── game_logic.v
│   ├── powerup_lfsr.v
│   └── video_renderer.v
├── constrs/
│   └── brick_breaker.xdc
├── tb/
│   ├── tb_brick_breaker.v
│   ├── tb_clk_div_25mhz.v
│   ├── tb_vga_controller.v
│   ├── tb_input_controller.v
│   ├── tb_game_logic.v
│   ├── tb_powerup_lfsr.v
│   └── tb_video_renderer.v
├── bitstream/
│   └── brick_breaker_top.bit
├── reports/                # Báo cáo kỹ thuật xuất từ Vivado
├── images/
│   ├── block_diagram.png
│   ├── hardware.png
│   ├── module_hierarchy.png
│   ├── gameplay.jpeg
│   ├── level_complete.jpeg
│   ├── shop.jpeg
│   ├── shop_preview.jpeg
│   ├── shop_purchased.jpeg
│   ├── simulation.png
│   ├── utilization.png
│   └── timing_summary.png
├── scripts/
│   └── create_project.tcl
├── .gitignore
└── README.md
```

Các thư mục làm việc do Vivado tự sinh không được đưa vào repository. Các báo cáo trong [reports/](reports/) là báo cáo kỹ thuật của Vivado.

## 7. Tạo project và nạp FPGA

### Tạo lại project bằng Tcl Script (Vivado 2022.2)

1. Tải và giải nén repository.
2. Mở Vivado khi chưa mở project nào.
3. Trong **Tcl Console**, chạy lệnh sau và thay đường dẫn ví dụ bằng vị trí thực tế của repository:

```tcl
source {D:/FPGA/Brick-Breaker-FPGA/scripts/create_project.tcl}
```

Script [create_project.tcl](scripts/create_project.tcl) tạo project trong thư mục `build/`, thêm RTL, XDC và testbench, chọn FPGA part `xc7a35ticsg324-1L` và đặt `brick_breaker_top` làm top-level. Simulation top mặc định là `tb_brick_breaker`.

Sau khi tạo thành công, có thể mở lại `build/Brick_Breaker.xpr` ở những lần sau. Chọn **Run Synthesis → Run Implementation → Generate Bitstream** để tạo bitstream mới.

### Tạo project thủ công (phương án thay thế)

1. Tải mã nguồn từ GitHub (Code → Download ZIP) và giải nén.
2. Mở Vivado, chọn **Create Project → RTL Project**.
3. Chọn FPGA part `xc7a35ticsg324-1L`.
4. Thêm toàn bộ file `.v` trong [rtl/](rtl/) vào **Design Sources**.
5. Thêm file [brick_breaker.xdc](constrs/brick_breaker.xdc) vào **Constraints** và các testbench trong [tb/](tb/) vào **Simulation Sources**.
6. Đặt `brick_breaker_top` làm top module cho thiết kế.
7. Chạy **Run Synthesis → Run Implementation → Generate Bitstream** để tạo `brick_breaker_top.bit`.

### Kết nối và nạp thiết kế

1. Kết nối Pmod VGA với hai cổng JA và JB trên Arty A7-35T, đúng ánh xạ trong XDC. Nối màn hình qua cáp VGA.
2. Kết nối kit FPGA với máy tính qua USB-JTAG.
3. Trong Vivado, mở **Hardware Manager → Open Target → Auto Connect**.
4. Chọn **Program Device**, chọn file [brick_breaker_top.bit](bitstream/brick_breaker_top.bit) có sẵn trong repository (hoặc file bitstream tự tạo) và nạp.
5. Nhấn BTN3 để reset, sau đó sử dụng các nút nhấn trên kit để chơi.

## 8. Mô phỏng và kiểm thử

Trong Vivado, chọn testbench trong **Simulation Sources**, chọn **Set as Top → Run Behavioral Simulation**, sau đó nhập `run all` trong Tcl Console để chạy hết quá trình kiểm thử.

Kết quả mô phỏng ghi nhận trong báo cáo đồ án:

| Testbench | Nội dung kiểm thử | Kết quả |
| --- | --- | :---: |
| `tb_clk_div_25mhz` | Tần số, chu kỳ và hoạt động bộ chia clock | PASS |
| `tb_vga_controller` | Tọa độ, vùng hiển thị, HSYNC và VSYNC của khung hình | PASS |
| `tb_input_controller` | Đồng bộ, chống dội và xung điều khiển | PASS |
| `tb_game_logic` | Chuyển động, va chạm, cấp độ, điểm số, coin và Shop | PASS |
| `tb_powerup_lfsr` | Chuỗi LFSR, sinh, di chuyển và thu thập vật phẩm | PASS |
| `tb_video_renderer` | Màu các đối tượng, thông báo và giao diện Shop | PASS |
| `tb_brick_breaker` | Kiểm thử tích hợp hệ thống | PASS |

Cả bảy testbench ghi nhận 0 lỗi. Kết quả kiểm thử tích hợp trong Tcl Console: `ALL BRICK BREAKER TESTS PASSED`.

![Dạng sóng và kết quả kiểm thử tích hợp hệ thống](images/simulation.png)

## 9. Kết quả tổng hợp và triển khai

### Mức sử dụng tài nguyên sau Implementation

| Tài nguyên | Đã sử dụng | Khả dụng | Tỷ lệ |
| --- | ---: | ---: | ---: |
| Slice LUT | 1839 | 20800 | 8,84% |
| Slice Register | 322 | 41600 | 0,77% |
| Slice | 584 | 8150 | 7,17% |
| Block RAM Tile | 0 | 50 | 0% |
| DSP | 0 | 90 | 0% |
| Bonded IOB | 22 | 210 | 10,48% |
| BUFGCTRL | 2 | 32 | 6,25% |

![Kết quả sử dụng tài nguyên theo phân cấp thiết kế](images/utilization.png)

### Định tuyến và phân tích định thời

| Chỉ tiêu | Kết quả |
| --- | --- |
| Trạng thái định tuyến | Fully Routed — 2224/2224 mạng cần định tuyến |
| Lỗi định tuyến / DRC | 0 / 0 |
| WNS (Setup) | +6,590 ns |
| WHS (Hold) | +0,034 ns |
| WPWS (Pulse Width) | +4,500 ns |
| TNS / THS / TPWS | 0 ns |
| Công suất trên chip ước tính | 0,067 W |

![Timing Summary sau định tuyến trong Vivado](images/timing_summary.png)

Các số liệu trên lấy từ báo cáo Vivado của dự án gốc. Tất cả các ràng buộc định thời đã khai báo được đáp ứng; tuy nhiên, 4 cổng vào và 17 cổng ra chưa có ràng buộc trễ I/O. Công suất là giá trị ước tính bằng phương pháp vectorless, không phải số đo thực tế.

## 10. Kết quả thử nghiệm thực tế

Thiết kế đã được nạp lên kit Digilent Arty A7-35T và thử nghiệm với màn hình VGA. Các chức năng điều khiển thanh đỡ, chơi game, tạm dừng, thông báo hoàn thành cấp độ, kết thúc trò chơi, xem trước và mua màu trong Shop được kiểm tra theo các kịch bản của báo cáo.

### Thử nghiệm chức năng Shop

| Trước khi mua | Xem trước màu | Sau khi mua |
| :---: | :---: | :---: |
| <img src="images/shop.jpeg" alt="Giao diện Shop với số dư 110 coin" width="280"> | <img src="images/shop_preview.jpeg" alt="Xem trước màu thanh đỡ giá 70 coin" width="280"> | <img src="images/shop_purchased.jpeg" alt="Sau khi mua, số dư còn 40 coin" width="280"> |

Trong kịch bản trên, người chơi có 110 coin, xem trước màu thanh đỡ giá 70 coin và xác nhận mua. Sau khi mua, số dư còn 40 coin và màu được mở khóa.

**[Xem video demo sản phẩm trên Google Drive](https://drive.google.com/file/d/1ZlyLcEG_GaOHELX1MJUwQIUbM5M99Ahu/view?usp=sharing)**

## 11. Hạn chế và hướng phát triển

- Bổ sung cấp độ, loại gạch, vật phẩm và cải thiện giao diện đồ họa.
- Tích hợp âm thanh và mở rộng điều khiển bằng bàn phím hoặc tay cầm.
- Khảo sát lưu điểm cao nhất, coin và quyền sở hữu màu vào bộ nhớ không mất dữ liệu.
- Khảo sát MMCM/Clocking Wizard để cải thiện độ chính xác clock pixel; hoàn thiện ràng buộc trễ I/O và kiểm tra lại độ dư hold.
- Mở rộng kiểm thử các trường hợp va chạm tại góc, phân bố vật phẩm và kịch bản chơi toàn bộ ván.

## 12. Tài liệu tham khảo

- Xilinx, *7 Series FPGAs Data Sheet: Overview*, DS180.
- Digilent, *Arty A7 Reference Manual*.
- Digilent, *Pmod VGA Reference Manual*, Rev. C.
- AMD Xilinx, *Vivado Design Suite User Guide: Using Constraints*, UG903, 2022.2.
- VESA, *Display Monitor Timing Standard (DMT)*, Version 1.0, Revision 13.
- AMD Xilinx, *Vivado Design Suite User Guide: Design Analysis and Closure Techniques*, UG906, 2022.2.
- IEEE, *IEEE Standard for Verilog Hardware Description Language*, IEEE Std 1364-2005.
