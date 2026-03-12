(module
  ;; WASI print
  (import "wasi_snapshot_preview1" "fd_write"
    (func $fd_write (param i32 i32 i32 i32) (result i32))
  )

  (memory (export "memory") 10)

  (global $N_TRAIN (mut i32) (i32.const 100))   
  (global $N_TEST  (mut i32) (i32.const 20))     
  (global $NUM_FEATURES (mut i32) (i32.const 25));; <--- number of features
  (global $X_TRAIN_BASE (mut i32) (i32.const  16384)) ;; 16 KiB
  (global $Y_TRAIN_BASE (mut i32) (i32.const  30784)) 
  (global $X_TEST_BASE  (mut i32) (i32.const  45184))
  (global $Y_TEST_BASE  (mut i32) (i32.const  48064))
  (global $W_BASE       (mut i32) (i32.const  65536)) 
  (global $B_BASE       (mut i32) (i32.const  66000)) 
  (global $DW_BASE (mut i32) (i32.const 70000)) ;; gradient buffer 

  ;; ------------------------------------------------------------------

  (func $row_bytes (result i32)
    (i32.mul (i32.const 8) (global.get $NUM_FEATURES))
  )

  (func $print_str (param $ptr i32) (param $len i32)
    (call $fd_write
      (i32.const 1)            ;; stdout
      (local.get $ptr)      
      (i32.const 1)
      (i32.const 1024)
    )
    drop
  )

  (func $write_buf (param $bufptr i32) (param $buflen i32)
    (i32.store (i32.const 2048) (local.get $bufptr))
    (i32.store (i32.const 2052) (local.get $buflen))
    (call $fd_write
      (i32.const 1)       ;; stdout
      (i32.const 2048)   
      (i32.const 1)
      (i32.const 2060)    
    )
    drop
  )

  (func $u32_to_ascii (param $val i32) (result i32 i32)
    (local $v i32)
    (local $p i32)
    (local $i i32)
    (local $j i32)
    (local $start i32)
    (local $a i32)
    (local $b i32)
    (local.set $v (local.get $val))
    (local.set $p (i32.const 3000))
    (local.set $start (local.get $p))

    ;; handle zero specially
    (if (i32.eqz (local.get $v))
      (then
        (i32.store8 (local.get $p) (i32.const 48)) ;; '0'
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
      )
      (else
        (block $b
          (loop $l
            (i32.store8 (local.get $p)
              (i32.add (i32.const 48)
                (i32.rem_u (local.get $v) (i32.const 10))
              )
            )
            (local.set $v (i32.div_u (local.get $v) (i32.const 10)))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br_if $l (i32.ne (local.get $v) (i32.const 0)))
          )
        )
      )
    )

    (local.set $i (local.get $start))
    (local.set $j (i32.sub (local.get $p) (i32.const 1)))
    (block
      (loop
        (br_if 1 (i32.ge_u (local.get $i) (local.get $j)))
        (local.set $a (i32.load8_u (local.get $i)))
        (local.set $b (i32.load8_u (local.get $j)))
        (i32.store8 (local.get $i) (local.get $b))
        (i32.store8 (local.get $j) (local.get $a))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (local.set $j (i32.sub (local.get $j) (i32.const 1)))
        br 0
      )
    )
    (return (local.get $start) (i32.sub (local.get $p) (local.get $start)))
  )


  ;; ---------- print epoch + RMSE (RMSE passed as f64)
  ;; We will multiply RMSE by 1000 and print integer thousandths for simplicity becuse printing floating point numbers is very problematic
  (func $print_epoch_rmse (param $epoch i32) (param $rmse f64)
    (local $scaled i32)
    ;; (local $ptr i32)
    ;; (local $len i32)
    (local $p i32)
    (local $l i32)
    ;; scaled = (int)(rmse * 1000.0 + 0.5)


    (local.set $scaled
        (i32.trunc_sat_f64_s
            (f64.add
                (f64.mul (local.get $rmse) (f64.const 1000.0))
                (f64.const 0.5)
            )
        )
    )

    ;; "Epoch " + epoch + ": RMSE(x1000)=" + scaled + "\n"
    ;; write "Epoch "
    (i32.store8 (i32.const 3100) (i32.const 69)) ;; 'E'
    (i32.store8 (i32.const 3101) (i32.const 112)) ;; 'p'
    (i32.store8 (i32.const 3102) (i32.const 111)) ;; 'o'
    (i32.store8 (i32.const 3103) (i32.const 99))  ;; 'c'
    (i32.store8 (i32.const 3104) (i32.const 104)) ;; 'h'
    (i32.store8 (i32.const 3105) (i32.const 32))  ;; ' '
    (i32.store8 (i32.const 3106) (i32.const 0))   ;; null temp

    ;; convert epoch

    (call $u32_to_ascii (local.get $epoch))
    (local.set $p) (local.set $l) 

    (call $write_buf (i32.const 3100) (i32.const 6))

    ;; print epoch number
    
    (call $u32_to_ascii (local.get $epoch))
    (local.set $l)
    (local.set $p)
    

    (call $write_buf (local.get $p) (local.get $l))
    
    ;; print ": RMSE(x1000)="
    (i32.store8 (i32.const 3200) (i32.const 58)) ;; ':'
    (i32.store8 (i32.const 3201) (i32.const 32)) ;; ' '
    (i32.store8 (i32.const 3202) (i32.const 82)) ;; 'R'
    (i32.store8 (i32.const 3203) (i32.const 77)) ;; 'M'
    (i32.store8 (i32.const 3204) (i32.const 83)) ;; 'S'
    (i32.store8 (i32.const 3205) (i32.const 69)) ;; 'E'
    (i32.store8 (i32.const 3206) (i32.const 40)) ;; '('
    (i32.store8 (i32.const 3207) (i32.const 120)) ;; 'x'
    (i32.store8 (i32.const 3208) (i32.const 49))  ;; '1'
    (i32.store8 (i32.const 3209) (i32.const 48))  ;; '0'
    (i32.store8 (i32.const 3210) (i32.const 48))  ;; '0'
    (i32.store8 (i32.const 3211) (i32.const 48))  ;; '0'
    (i32.store8 (i32.const 3212) (i32.const 41))  ;; ')'
    (i32.store8 (i32.const 3213) (i32.const 61))  ;; '='
    (i32.store8 (i32.const 3214) (i32.const 0))
    (call $write_buf (i32.const 3200) (i32.const 14))

    ;; print scaled
    (call $u32_to_ascii (local.get $scaled))
    (local.set $l)
    (local.set $p)
    
    (call $write_buf (local.get $p) (local.get $l))

    ;; print newline
    (i32.store8 (i32.const 3300) (i32.const 10))
    (call $write_buf (i32.const 3300) (i32.const 1))
  )

  ;; ---------- Numeric helpers to load/store f64 at computed addresses
  (func $load_f64_at (param $addr i32) (result f64)
    (f64.load (local.get $addr))
  )
  (func $store_f64_at (param $addr i32) (param $v f64)
    (f64.store (local.get $addr) (local.get $v))
  )

  ;; ---------- Compute z = X * w + b for a single row i (z is f64)
  (func $row_dot (param $row_index i32) (param $wbase i32) (param $xbase i32) (param $cols i32) (result f64)
    (local $sum f64)
    (local $j i32)
    (local $wv f64)
    (local $xv f64)
    (local $wptr i32)
    (local $offset i32)
    (local.set $sum (f64.const 0))
    (local.set $j (i32.const 0))
    (block $out
      (loop $loop
        (br_if $out (i32.ge_u (local.get $j) (local.get $cols)))        
        (local.set $offset
          (i32.add
            (local.get $xbase)
            (i32.mul
              (i32.add
                (i32.mul (local.get $row_index) (local.get $cols))
                (local.get $j)
              )
              (i32.const 8)
            )
          )
        )
        
        (local.set $xv (f64.load (local.get $offset)))
        ;; w_ptr = wbase + j*8
        
        (local.set $wptr (i32.add (local.get $wbase) (i32.mul (local.get $j) (i32.const 8))))
        (local.set $wv (f64.load (local.get $wptr)))
        (local.set $sum (f64.add (local.get $sum) (f64.mul (local.get $xv) (local.get $wv))))
        (local.set $j (i32.add (local.get $j) (i32.const 1)))
        br 0
      )
    )
    (return (local.get $sum))
  )

  ;; ---------- sigmoid
    (func $fast_exp (param $x f64) (result f64)
    (local $n i32)
    (local $r f64)
    (local $e_r f64)
    (local $ln2 f64)
    (local $r2 f64)
    (local $r3 f64)

    (local.set $ln2 (f64.const 0.6931471805599453))

    ;; n = round(x / ln2)
    (local.set $n
        (i32.trunc_f64_s
        (f64.add
            (f64.div (local.get $x) (local.get $ln2))
            (f64.const 0.5)
        )
        )
    )

    ;; r = x - n*ln2
    (local.set $r
        (f64.sub (local.get $x) (f64.mul (f64.convert_i32_s (local.get $n)) (local.get $ln2)))
    )

    ;; polynomial approximation e^r ~ 1 + r + r^2/2 + r^3/6
    (local.set $r2 (f64.mul (local.get $r) (local.get $r)))
    (local.set $r3 (f64.mul (local.get $r2) (local.get $r)))
    (local.set $e_r
        (f64.add
        (f64.add
            (f64.add (f64.const 1) (local.get $r))
            (f64.mul (f64.const 0.5) (local.get $r2))
        )
        (f64.mul (f64.const 0.16666666666666666) (local.get $r3))
        )
    )

    ;; result = e_r * 2^n
    (return
        (f64.mul
        (local.get $e_r)
        (f64.reinterpret_i64
            (i64.shl
            (i64.add (i64.const 1023) (i64.extend_i32_s (local.get $n)))
            (i64.const 52)
            )
        )
        )
    )
    )
;; sigmoid(z) = 1 / (1 + e^-z)
(func $sigmoid_fast (param $z f64) (result f64)
  (local $negz f64)
  (local $exp_negz f64)
  (local $one_plus_exp f64)
  (local $n i32)
  (local $r f64)
  (local $e_r f64)
  (local $r2 f64)
  (local $r3 f64)
  (local $ln2 f64)
  ;; compute -z
  (local.set $negz (f64.neg (local.get $z)))

  (local.set $ln2 (f64.const 0.6931471805599453))

  ;; n = round(-z / ln2)
  (local.set $n
    (i32.trunc_f64_s
      (f64.add
        (f64.div (local.get $negz) (local.get $ln2))
        (f64.const 0.5)
      )
    )
  )

  ;; r = -z - n*ln2
  (local.set $r
    (f64.sub (local.get $negz) (f64.mul (f64.convert_i32_s (local.get $n)) (local.get $ln2)))
  )

  (local.set $r2 (f64.mul (local.get $r) (local.get $r)))
  (local.set $r3 (f64.mul (local.get $r2) (local.get $r)))
  (local.set $e_r
    (f64.add
      (f64.add
        (f64.add (f64.const 1.0) (local.get $r))
        (f64.mul (f64.const 0.5) (local.get $r2))
      )
      (f64.mul (f64.const 0.16666666666666666) (local.get $r3))
    )
  )

  (local.set $exp_negz
    (f64.mul
      (local.get $e_r)
      (f64.reinterpret_i64
        (i64.shl
          (i64.add (i64.const 1023) (i64.extend_i32_s (local.get $n)))
          (i64.const 52)
        )
      )
    )
  )

  ;; sigmoid = 1 / (1 + e^-z)
  (local.set $one_plus_exp (f64.add (f64.const 1.0) (local.get $exp_negz)))
  (return (f64.div (f64.const 1.0) (local.get $one_plus_exp)))
)



  ;; ---------- compute RMSE over dataset (Xbase, ybase, nrows, wbase, b)
  (func $compute_rmse (param $xbase i32) (param $ybase i32) (param $nrows i32) (param $wbase i32) (param $baddr i32) (param $cols i32) (result f64)
    (local $i i32)
    (local $sumSq f64)
    (local $dot f64)
    (local $yhat f64)
    (local $y f64)
    (local $d f64)
    (local $m f64)
    (local.set $i (i32.const 0))
    (local.set $sumSq (f64.const 0))
    (block $done
      (loop $loop
        (br_if $done (i32.ge_u (local.get $i) (local.get $nrows)))
        ;; z = dot + b
        
        (local.set $dot (call $row_dot (local.get $i) (local.get $wbase) (local.get $xbase) (local.get $cols)))
        (local.set $dot (f64.add (local.get $dot) (call $load_f64_at (local.get $baddr))))
        (local.set $yhat (call $sigmoid_fast (local.get $dot)))
        ;; y = f64.load(ybase + i*8)
        (local.set $y (f64.load (i32.add (local.get $ybase) (i32.mul (local.get $i) (i32.const 8)))))
        (local.set $d (f64.sub (local.get $yhat) (local.get $y)))
        (local.set $sumSq (f64.add (local.get $sumSq) (f64.mul (local.get $d) (local.get $d))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        br 0
      )
    )
    ;; mean = sumSq / nrows
    (local.set $m (f64.div (local.get $sumSq) (f64.convert_i32_u (local.get $nrows))))
    (return (f64.sqrt (local.get $m)))
  )

  ;; ---------- compute gradient dw 
  (func $compute_gradients (param $xbase i32) (param $ybase i32) (param $nrows i32) (param $wbase i32) (param $baddr i32) (param $cols i32) (result f64)
    (local $j i32)
    (local $db f64)
    (local $yhat f64) 
    (local $i i32)
    (local $y f64) 
    (local $p i32) 
    (local $err f64) 
    (local $mrec f64) 
    (local $z f64) 
    (local $xij f64)
    (local $dwptr i32) 
    (local $curdw f64) 
    (local $val f64) 
    (local.set $j (i32.const 0))
    (block $done_init
      (loop $lin
        (br_if $done_init (i32.ge_u (local.get $j) (local.get $cols)))
        (f64.store
            (i32.add (global.get $DW_BASE)
            (i32.mul (local.get $j) (i32.const 8)))
            (f64.const 0.0))
        (local.set $j (i32.add (local.get $j) (i32.const 1)))
        br 0
      )
    )

    ;; db 
    (local.set $db (f64.const 0.0))
    ;; for each sample
    (local.set $i (i32.const 0))
    (block $done_outer
      (loop $outer
        (br_if $done_outer (i32.ge_u (local.get $i) (local.get $nrows)))
        (local.set $z (call $row_dot (local.get $i) (local.get $wbase) (local.get $xbase) (local.get $cols)))
        (local.set $z (f64.add (local.get $z) (call $load_f64_at (local.get $baddr))))
        (local.set $yhat (call $sigmoid_fast (local.get $z)))
        (local.set $y (f64.load (i32.add (local.get $ybase) (i32.mul (local.get $i) (i32.const 8)))))
        (local.set $err (f64.sub (local.get $yhat) (local.get $y)))
        (local.set $db (f64.add (local.get $db) (local.get $err)))
        (local.set $j (i32.const 0))
        (block $outj
          (loop $loopj
            (br_if $outj (i32.ge_u (local.get $j) (local.get $cols)))
            (local.set $xij (f64.load (i32.add (local.get $xbase) (i32.mul (i32.add (i32.mul (local.get $i) (local.get $cols)) (local.get $j)) (i32.const 8)))))
            ;; current dw
            (local.set $dwptr
                (i32.add (global.get $DW_BASE)
                (i32.mul (local.get $j) (i32.const 8))))

            (local.set $curdw (f64.load (local.get $dwptr)))
            (local.set $curdw (f64.add (local.get $curdw) (f64.mul (local.get $xij) (local.get $err))))
            (f64.store (local.get $dwptr) (local.get $curdw))
            (local.set $j (i32.add (local.get $j) (i32.const 1)))
            br 0
          )
        )
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        br 0
      )
    )

    ;; dw = (1/m) * dw ; db = (1/m) * db
    (local.set $mrec (f64.div (f64.const 1.0) (f64.convert_i32_u (local.get $nrows))))
    (local.set $j (i32.const 0))
    (block $done_fin
      (loop $fin
        (br_if $done_fin (i32.ge_u (local.get $j) (local.get $cols)))
        (local.set $p
            (i32.add (global.get $DW_BASE)
            (i32.mul (local.get $j) (i32.const 8))))

        (local.set $val (f64.load (local.get $p)))
        (f64.store (local.get $p) (f64.mul (local.get $val) (local.get $mrec)))
        (local.set $j (i32.add (local.get $j) (i32.const 1)))
        br 0
      )
    )

    (local.set $db (f64.mul (local.get $db) (local.get $mrec)))
    (return (local.get $db))
  )

  ;; ---------- apply gradient update: w -= lr * dw, b -= lr * db
  (func $apply_update (param $wbase i32) (param $cols i32) (param $lr f64) (param $db f64)
    (local $j i32) 
    (local $bval f64) 
    (local $p i32) 
    (local $w f64) 
    (local $dw f64)
    (local $upd f64)  
    (local.set $j (i32.const 0))
    (block $done
      (loop
        (br_if $done (i32.ge_u (local.get $j) (local.get $cols)))
        (local.set $p (i32.add (local.get $wbase) (i32.mul (local.get $j) (i32.const 8))))
        (local.set $w  (f64.load (local.get $p)))
        (local.set $dw
        (f64.load
            (i32.add (global.get $DW_BASE)
                    (i32.mul (local.get $j) (i32.const 8)))))

        (local.set $upd (f64.mul (local.get $lr) (local.get $dw)))
        (f64.store (local.get $p) (f64.sub (local.get $w) (local.get $upd)))
        (local.set $j (i32.add (local.get $j) (i32.const 1)))
        br 0
      )
    )
    (local.set $bval (f64.load (global.get $B_BASE)))
    (local.set $bval (f64.sub (local.get $bval) (f64.mul (local.get $lr) (local.get $db))))
    (f64.store (global.get $B_BASE) (local.get $bval))
  )

  ;; ---------- TRAIN function: epochs (i32), lr (f64) ----------
  (func $train (param $epochs i32) (param $lr f64)
    (local $i i32)
    (local $epoch_alias i32)
    (local $rmse f64)
    (local $db f64) 
    (local.set $i (i32.const 0))
    (local.set $epoch_alias (i32.div_u (local.get $epochs) (i32.const 10)))
    (block $done
      (loop $loop
        (br_if $done (i32.ge_u (local.get $i) (local.get $epochs)))
        ;; compute gradients, returns db
        (local.set $db (call $compute_gradients (global.get $X_TRAIN_BASE) (global.get $Y_TRAIN_BASE) (global.get $N_TRAIN) (global.get $W_BASE) (global.get $B_BASE) (global.get $NUM_FEATURES)))
        ;; apply update
        (call $apply_update (global.get $W_BASE) (global.get $NUM_FEATURES) (local.get $lr) (local.get $db))
        (if (i32.eq (i32.rem_u (local.get $i) (local.get $epoch_alias)) (i32.const 0))
          (then
            (local.set $rmse (call $compute_rmse (global.get $X_TRAIN_BASE) (global.get $Y_TRAIN_BASE) (global.get $N_TRAIN) (global.get $W_BASE) (global.get $B_BASE) (global.get $NUM_FEATURES)))
            ;; print epoch and rmse
            (call $print_epoch_rmse (local.get $i) (local.get $rmse))
          )
        )
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        br 0
      )
    )
  )

  ;; ---------- inference on test set and print RMSE ----------
  (func $compute_accuracy
  (param $xbase i32) (param $ybase i32) (param $nrows i32)
  (param $wbase i32) (param $baddr i32) (param $cols i32)
  (result f64)

  (local $i i32)
  (local $correct i32)
  (local $z f64)
  (local $yhat f64)
  (local $pred i32)
  (local $label i32)

  (local.set $i (i32.const 0))
  (local.set $correct (i32.const 0))

  (block $done
    (loop
      (br_if $done (i32.ge_u (local.get $i) (local.get $nrows)))

      ;; z = dot(x, w) + b
      (local.set $z
        (f64.add
          (call $row_dot
            (local.get $i)
            (local.get $wbase)
            (local.get $xbase)
            (local.get $cols)
          )
          (f64.load (local.get $baddr))
        )
      )

      ;; yhat = sigmoid(z)
      (local.set $yhat (call $sigmoid_fast (local.get $z)))

      ;; pred = (yhat >= 0.5) ? 1 : 0
      (local.set $pred
        (select
          (i32.const 1)
          (i32.const 0)
          (f64.ge (local.get $yhat) (f64.const 0.5))
        )
      )

      ;; label = (y == 1.0) ? 1 : 0
      (local.set $label
        (select
          (i32.const 1)
          (i32.const 0)
          (f64.eq
            (f64.load
              (i32.add
                (local.get $ybase)
                (i32.mul (local.get $i) (i32.const 8))
              )
            )
            (f64.const 1.0)
          )
        )
      )

      ;; correct++
      (if (i32.eq (local.get $pred) (local.get $label))
        (then
          (local.set $correct
            (i32.add (local.get $correct) (i32.const 1))
          )
        )
      )

      (local.set $i (i32.add (local.get $i) (i32.const 1)))
      br 0
    )
  )

  ;; accuracy = correct / nrows
  (f64.div
    (f64.convert_i32_u (local.get $correct))
    (f64.convert_i32_u (local.get $nrows))
  )
)


(func $compute_f1
  (param $xbase i32) (param $ybase i32) (param $nrows i32)
  (param $wbase i32) (param $baddr i32) (param $cols i32)
  (result f64)

  (local $i i32)
  (local $tp i32) (local $fp i32) (local $fn i32)
  (local $z f64) (local $yhat f64) (local $y f64)
  (local $p f64) (local $r f64)

  (local.set $i (i32.const 0))
  (local.set $tp (i32.const 0))
  (local.set $fp (i32.const 0))
  (local.set $fn (i32.const 0))

  (block $done
    (loop
      (br_if $done (i32.ge_u (local.get $i) (local.get $nrows)))

      (local.set $z
        (f64.add
          (call $row_dot (local.get $i) (local.get $wbase) (local.get $xbase) (local.get $cols))
          (f64.load (local.get $baddr))
        )
      )

      (local.set $yhat (call $sigmoid_fast (local.get $z)))
      (local.set $y
        (f64.load
          (i32.add (local.get $ybase) (i32.mul (local.get $i) (i32.const 8)))
        )
      )

      (if (f64.ge (local.get $yhat) (f64.const 0.5))
        (then
          (if (f64.eq (local.get $y) (f64.const 1.0))
            (then (local.set $tp (i32.add (local.get $tp) (i32.const 1))))
            (else (local.set $fp (i32.add (local.get $fp) (i32.const 1))))
          )
        )
        (else
          (if (f64.eq (local.get $y) (f64.const 1.0))
            (then (local.set $fn (i32.add (local.get $fn) (i32.const 1))))
          )
        )
      )

      (local.set $i (i32.add (local.get $i) (i32.const 1)))
      br 0
    )
  )

  ;; precision
  (local.set $p
    (f64.div
      (f64.convert_i32_u (local.get $tp))
      (f64.convert_i32_u (i32.add (local.get $tp) (local.get $fp)))
    )
  )

  ;; recall
  (local.set $r
    (f64.div
      (f64.convert_i32_u (local.get $tp))
      (f64.convert_i32_u (i32.add (local.get $tp) (local.get $fn)))
    )
  )

  ;; f1
  (f64.div
    (f64.mul (f64.const 2.0) (f64.mul (local.get $p) (local.get $r)))
    (f64.add (local.get $p) (local.get $r))
  )
)



(func $test_and_print
  (local $acc f64)
  (local $f1 f64)
  (local $acc_pct i32)
  (local $f1_pct i32)
  (local $l1 i32)
  (local $p1 i32)
  (local $l2 i32)
  (local $p2 i32)
  (local $rmse f64)
  (local $rmse_scaled i32)
  (local $lr i32)
  (local $pr i32)
  (local.set $acc
    (call $compute_accuracy
      (global.get $X_TEST_BASE)
      (global.get $Y_TEST_BASE)
      (global.get $N_TEST)
      (global.get $W_BASE)
      (global.get $B_BASE)
      (global.get $NUM_FEATURES)
    )
  )

  (local.set $f1
    (call $compute_f1
      (global.get $X_TEST_BASE)
      (global.get $Y_TEST_BASE)
      (global.get $N_TEST)
      (global.get $W_BASE)
      (global.get $B_BASE)
      (global.get $NUM_FEATURES)
    )
  )

  ;; print "TEST"
  (i32.store8 (i32.const 3200) (i32.const 84))
  (i32.store8 (i32.const 3201) (i32.const 69))
  (i32.store8 (i32.const 3202) (i32.const 83))
  (i32.store8 (i32.const 3203) (i32.const 84))
  (i32.store8 (i32.const 3204) (i32.const 10)) ;; \n
  (call $write_buf (i32.const 3200) (i32.const 5))

  
  (local.set $acc_pct
    (i32.trunc_f64_s
        (f64.add
        (f64.mul (local.get $acc) (f64.const 100.0))
        (f64.const 0.5)
        )
    )
   )

    ;; f1_pct = round(f1 * 100)
    
    (local.set $f1_pct
    (i32.trunc_f64_s
        (f64.add
        (f64.mul (local.get $f1) (f64.const 100.0))
        (f64.const 0.5)
        )
    )
    )
        (local.set $rmse
      (call $compute_rmse
        (global.get $X_TEST_BASE)
        (global.get $Y_TEST_BASE)
        (global.get $N_TEST)
        (global.get $W_BASE)
        (global.get $B_BASE)
        (global.get $NUM_FEATURES)
      )
    )

    (local.set $rmse_scaled
      (i32.trunc_f64_s
        (f64.add
          (f64.mul (local.get $rmse) (f64.const 1000.0))
          (f64.const 0.5)
        )
      )
    )
    ;; "acc: "
    (i32.store8 (i32.const 3200) (i32.const 97)) ;; a
    (i32.store8 (i32.const 3201) (i32.const 99)) ;; c
    (i32.store8 (i32.const 3202) (i32.const 99)) ;; c
    (i32.store8 (i32.const 3203) (i32.const 58)) ;; :
    (i32.store8 (i32.const 3204) (i32.const 32)) ;; space
    (i32.store8 (i32.const 3205) (i32.const 0))
    (call $write_buf (i32.const 3200) (i32.const 5))

    (call $u32_to_ascii (local.get $acc_pct))
    (local.set $l1)   ;; len
    (local.set $p1)   ;; ptr
    (call $write_buf (local.get $p1) (local.get $l1))
    
    ;; " %\n"
    (i32.store8 (i32.const 3210) (i32.const 32)) ;; space
    (i32.store8 (i32.const 3211) (i32.const 37)) ;; %
    (i32.store8 (i32.const 3212) (i32.const 10)) ;; \n
    (i32.store8 (i32.const 3213) (i32.const 0))
    (call $write_buf (i32.const 3210) (i32.const 3))
    ;; "f1: "
    (i32.store8 (i32.const 3220) (i32.const 102)) ;; f
    (i32.store8 (i32.const 3221) (i32.const 49))  ;; 1
    (i32.store8 (i32.const 3222) (i32.const 58))  ;; :
    (i32.store8 (i32.const 3223) (i32.const 32))  ;; space
    (i32.store8 (i32.const 3224) (i32.const 0))
    (call $write_buf (i32.const 3220) (i32.const 4))    

    (call $u32_to_ascii (local.get $f1_pct))
    (local.set $l2)   ;; len
    (local.set $p2)   ;; ptr
    (call $write_buf (local.get $p2) (local.get $l2))
    
    ;; " %\n"
    (i32.store8 (i32.const 3230) (i32.const 32)) ;; space
    (i32.store8 (i32.const 3231) (i32.const 37)) ;; %
    (i32.store8 (i32.const 3232) (i32.const 10)) ;; \n
    (i32.store8 (i32.const 3233) (i32.const 0))
    (call $write_buf (i32.const 3230) (i32.const 3))

    (i32.store8 (i32.const 3240) (i32.const 114)) ;; r
    (i32.store8 (i32.const 3241) (i32.const 109)) ;; m
    (i32.store8 (i32.const 3242) (i32.const 115)) ;; s
    (i32.store8 (i32.const 3243) (i32.const 101)) ;; e
    (i32.store8 (i32.const 3244) (i32.const 40))  ;; (
    (i32.store8 (i32.const 3245) (i32.const 120)) ;; x
    (i32.store8 (i32.const 3246) (i32.const 49))  ;; 1
    (i32.store8 (i32.const 3247) (i32.const 48))  ;; 0
    (i32.store8 (i32.const 3248) (i32.const 48))  ;; 0
    (i32.store8 (i32.const 3249) (i32.const 48))  ;; 0
    (i32.store8 (i32.const 3250) (i32.const 41))  ;; )
    (i32.store8 (i32.const 3251) (i32.const 58))  ;; :
    (i32.store8 (i32.const 3252) (i32.const 32))  ;; space
    (i32.store8 (i32.const 3253) (i32.const 0))
    (call $write_buf (i32.const 3240) (i32.const 13))
    (call $u32_to_ascii (local.get $rmse_scaled))
    (local.set $lr)
    (local.set $pr)
    (call $write_buf (local.get $pr) (local.get $lr))
    (i32.store8 (i32.const 3260) (i32.const 10))
    (call $write_buf (i32.const 3260) (i32.const 1))


)

  ;; ---------- _start: entrypoint ----------
  (func $_start
    ;; Initialize weights to zero
    (local $j i32)
    (local.set $j (i32.const 0))
    (block $donew
      (loop
        (br_if $donew (i32.ge_u (local.get $j) (global.get $NUM_FEATURES)))
        (f64.store (i32.add (global.get $W_BASE) (i32.mul (local.get $j) (i32.const 8))) (f64.const 0.0))
        (local.set $j (i32.add (local.get $j) (i32.const 1)))
        br 0
      )
    )
    ;; initialize bias to 0.0
    (f64.store (global.get $B_BASE) (f64.const 0.0))

    ;; Train - set epochs and lr here:
    (call $train (i32.const 45000) (f64.const 0.001))

    ;; Final test
    (call $test_and_print)
  )

  (export "_start" (func $_start))
  (export "train" (func $train))
  (export "test_and_print" (func $test_and_print))
)
