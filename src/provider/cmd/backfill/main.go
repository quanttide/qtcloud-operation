// Command backfill 给存量反馈补审计属性（一次性迁移，可重复执行）。
//
// 时间取对象最后修改时间：file 驱动用文件 mtime，oss 驱动用 LastModified。
// created_by / updated_by 留空——历史记录没记过操作人，留空比编一个 ID 诚实。
package main

import (
	"encoding/json"
	"flag"
	"log"
	"strings"
	"time"

	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	_ "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage/oss"

	"github.com/quanttide/qtcloud-operation-provider/internal/config"
)

// collection 是要迁移的集合名，与反馈仓储的集合一致。
const collection = "feedbacks"

// auditZone 与 handler 的审计时区一致：固定东八区，不随宿主环境漂移。
var auditZone = time.FixedZone("CST", 8*60*60)

func main() {
	dryRun := flag.Bool("dry-run", false, "只打印将补齐的记录，不写回")
	flag.Parse()

	cfg := config.Load()
	path := cfg.DataDir
	if cfg.Driver == "oss" {
		path = cfg.OSSBucket
	}
	st, err := corestorage.New(corestorage.Config{
		Driver:          cfg.Driver,
		Path:            path,
		Endpoint:        cfg.OSSEndpoint,
		AccessKeyID:     cfg.OSSAccessKeyID,
		AccessKeySecret: cfg.OSSAccessKeySecret,
	})
	if err != nil {
		log.Fatalf("storage init: %v", err)
	}
	defer st.Close()

	listing, err := st.ListObjects(collection+"/", "")
	if err != nil {
		log.Fatalf("list %s: %v", collection, err)
	}

	var scanned, filled, skipped int
	for _, obj := range listing.Objects {
		if !strings.HasSuffix(obj.Key, ".json") {
			continue
		}
		scanned++

		raw, err := st.GetObject(obj.Key)
		if err != nil {
			log.Printf("跳过 %s：读取失败 %v", obj.Key, err)
			continue
		}
		var rec map[string]any
		if err := json.Unmarshal(raw, &rec); err != nil {
			log.Printf("跳过 %s：不是 JSON 对象 %v", obj.Key, err)
			continue
		}

		stamp := obj.UpdatedAt
		if stamp.IsZero() {
			stamp = time.Now()
		}
		if !fillAudit(rec, stamp.In(auditZone).Format(time.RFC3339)) {
			skipped++
			continue
		}

		out, err := json.Marshal(rec)
		if err != nil {
			log.Printf("跳过 %s：编码失败 %v", obj.Key, err)
			continue
		}
		if *dryRun {
			log.Printf("将补齐 %s", obj.Key)
			filled++
			continue
		}
		if err := st.PutObject(obj.Key, out); err != nil {
			log.Printf("跳过 %s：写回失败 %v", obj.Key, err)
			continue
		}
		filled++
	}

	log.Printf("%s：扫描 %d 条，补齐 %d 条，无需改动 %d 条（dry-run=%v）", collection, scanned, filled, skipped, *dryRun)
}

// fillAudit 给记录补四个审计键，返回是否有改动。
//
// 只补缺失或为空的值：已有值原样保留，重复执行不会覆盖真实审计数据。
func fillAudit(rec map[string]any, stamp string) bool {
	changed := false
	// 表示人的键落成键，缺了补空串——历史记录没记过操作人，不伪造。
	for _, key := range []string{"created_by", "updated_by"} {
		if _, ok := rec[key].(string); !ok {
			rec[key] = ""
			changed = true
		}
	}
	// 时间缺失用对象最后修改时间补上。
	for _, key := range []string{"created_at", "updated_at"} {
		if v, ok := rec[key].(string); !ok || v == "" {
			rec[key] = stamp
			changed = true
		}
	}
	return changed
}
